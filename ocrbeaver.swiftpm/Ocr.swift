import CoreGraphics
import Foundation
import ImageIO
import Vision

public enum Ocr {
    public static func tool(_ name: String? = nil, description: String? = nil) -> OCRTool {
        OCRTool(name: name, description: description)
    }

    public static func languages(_ quality: Quality = .accurate) -> [String] {
        var request = RecognizeTextRequest()
        request.recognitionLevel = quality == .fast ? .fast : .accurate
        return request.supportedRecognitionLanguages.map(\.minimalIdentifier)
    }

    public static func scan(
        _ image: CGImage,
        index: Int = 1,
        size: CGSize? = nil,
        options: Options = Options()
    ) async throws -> Page {
        let dimensions = size ?? CGSize(width: image.width, height: image.height)
        if options.structure && options.quality == .accurate {
            return try await document(image, index: index, size: dimensions, options: options)
        }
        return try await text(image, index: index, size: dimensions, options: options)
    }

    public static func run(_ url: URL, options: Options = Options()) async throws -> Scan {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else {
            throw Failure.image(url)
        }
        var pages: [Page] = []
        for index in 0..<CGImageSourceGetCount(source) {
            guard let image = CGImageSourceCreateImageAtIndex(source, index, nil) else {
                throw Failure.image(url)
            }
            pages.append(try await scan(image, index: index + 1, options: options))
        }
        return Scan(file: url.lastPathComponent, pages: pages)
    }

    private static func text(
        _ image: CGImage,
        index: Int,
        size: CGSize,
        options: Options
    ) async throws -> Page {
        var request = RecognizeTextRequest()
        request.recognitionLevel = options.quality == .fast ? .fast : .accurate
        request.automaticallyDetectsLanguage = options.automatic
        request.usesLanguageCorrection = options.correction
        request.customWords = options.words
        request.minimumTextHeightFraction = options.minimum
        request.recognitionLanguages = options.languages.map(Locale.Language.init(identifier:))
        let observations = try await request.perform(on: image)
        let lines = observations.compactMap { line($0, count: options.candidates) }
        return Page(index: index, width: size.width, height: size.height, lines: lines)
    }

    private static func document(
        _ image: CGImage,
        index: Int,
        size: CGSize,
        options: Options
    ) async throws -> Page {
        var request = RecognizeDocumentsRequest()
        var text = request.textRecognitionOptions
        text.automaticallyDetectLanguage = options.automatic
        text.useLanguageCorrection = options.correction
        text.customWords = options.words
        text.minimumTextHeightFraction = options.minimum
        text.maximumCandidateCount = min(max(options.candidates, 1), 10)
        text.recognitionLanguages = options.languages.map(Locale.Language.init(identifier:))
        request.textRecognitionOptions = text
        var codes = request.barcodeDetectionOptions
        codes.enabled = options.barcodes
        codes.coalesceCompositeSymbologies = true
        request.barcodeDetectionOptions = codes
        guard let document = try await request.perform(on: image).first?.document else {
            return Page(index: index, width: size.width, height: size.height, lines: [])
        }
        return Page(
            index: index,
            width: size.width,
            height: size.height,
            lines: document.text.lines.compactMap { line($0, count: options.candidates) },
            title: document.title?.transcript,
            paragraphs: document.paragraphs.map(\.transcript),
            lists: document.lists.map { $0.items.map(\.itemString) },
            tables: document.tables.map { table in
                table.rows.map { row in row.map { $0.content.text.transcript } }
            },
            barcodes: document.barcodes.compactMap(\.payloadString),
            detected: document.text.detectedData.map { String(describing: $0.match.details) }
        )
    }

    private static func line(_ observation: RecognizedTextObservation, count: Int) -> Line? {
        let candidates = observation.topCandidates(min(max(count, 1), 10))
        guard let first = candidates.first else { return nil }
        let range = first.string.startIndex..<first.string.endIndex
        let bounds = first.boundingBox(for: range)?.boundingBox ?? observation.boundingBox
        return Line(
            text: first.string,
            confidence: first.confidence,
            bounds: Bounds(bounds.cgRect),
            candidates: candidates.map { Candidate(text: $0.string, confidence: $0.confidence) },
            languages: observation.recognitionLanguages.map(\.minimalIdentifier),
            direction: observation.textDirection.map { String(describing: $0) },
            title: observation.isTitle,
            wrap: observation.shouldWrapToNextLine
        )
    }
}

public enum Failure: LocalizedError {
    case image(URL)
    case pdf(URL)
    case page(Int)
    case write(URL)

    public var errorDescription: String? {
        switch self {
        case .image(let url): "image: \(url.lastPathComponent)"
        case .pdf(let url): "pdf: \(url.lastPathComponent)"
        case .page(let index): "page: \(index)"
        case .write(let url): "write: \(url.lastPathComponent)"
        }
    }
}
