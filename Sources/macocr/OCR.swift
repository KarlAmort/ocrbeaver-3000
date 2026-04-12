import Cocoa
import Vision
import Foundation
import UniformTypeIdentifiers

// MARK: - OCR Engine

public struct OCREngine {

    public struct Options {
        public var fast: Bool
        public var languages: [String]
        public var autoDetect: Bool
        public var languageCorrection: Bool
        public var customWords: [String]
        public var minimumTextHeight: Float?
        public var candidates: Int
        public var dpi: CGFloat

        public init(fast: Bool = false, languages: [String] = [], autoDetect: Bool = false,
                    languageCorrection: Bool = true, customWords: [String] = [],
                    minimumTextHeight: Float? = nil, candidates: Int = 1, dpi: CGFloat = 200) {
            self.fast = fast
            self.languages = languages
            self.autoDetect = autoDetect
            self.languageCorrection = languageCorrection
            self.customWords = customWords
            self.minimumTextHeight = minimumTextHeight
            self.candidates = candidates
            self.dpi = dpi
        }
    }

    // MARK: - List Languages

    public static func supportedLanguages(fast: Bool) -> [String] {
        let level: VNRequestTextRecognitionLevel = fast ? .fast : .accurate
        let revision = VNRecognizeTextRequestRevision3
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = level
        request.revision = revision
        guard let langs = try? request.supportedRecognitionLanguages() else {
            return []
        }
        return langs
    }

    // MARK: - Recognize

    public static func recognize(url: URL, options: Options) -> OCRResult {
        let images = imageURLs(for: url, dpi: options.dpi)
        var allLines = [OCRResult.Line]()

        for imageURL in images {
            let img = NSImage(byReferencing: imageURL)
            guard let cgImage = img.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
                fputs("warning: cannot load '\(imageURL.lastPathComponent)'\n", stderr)
                continue
            }

            let lines = recognizeImage(cgImage, options: options)
            allLines.append(contentsOf: lines)

            // Clean up temp files from PDF conversion
            if imageURL != url {
                try? FileManager.default.removeItem(at: imageURL)
            }
        }

        return OCRResult(file: url.lastPathComponent, lines: allLines)
    }

    // MARK: - Core Recognition

    private static func recognizeImage(_ cgImage: CGImage, options: Options) -> [OCRResult.Line] {
        var result = [OCRResult.Line]()
        let semaphore = DispatchSemaphore(value: 0)

        let request = VNRecognizeTextRequest { req, error in
            defer { semaphore.signal() }

            if let error = error {
                fputs("warning: recognition error: \(error.localizedDescription)\n", stderr)
                return
            }

            guard let observations = req.results as? [VNRecognizedTextObservation] else { return }

            for obs in observations {
                let candidates = obs.topCandidates(options.candidates)
                for candidate in candidates {
                    let bb = obs.boundingBox
                    let line = OCRResult.Line(
                        text: candidate.string,
                        confidence: candidate.confidence,
                        boundingBox: (x: bb.origin.x, y: bb.origin.y, width: bb.size.width, height: bb.size.height)
                    )
                    result.append(line)
                }
            }
        }

        // Configure request
        request.recognitionLevel = options.fast ? .fast : .accurate
        request.usesLanguageCorrection = options.languageCorrection
        request.revision = VNRecognizeTextRequestRevision3
        request.automaticallyDetectsLanguage = options.autoDetect

        if !options.languages.isEmpty {
            request.recognitionLanguages = options.languages
        }

        if !options.customWords.isEmpty {
            request.customWords = options.customWords
        }

        if let minHeight = options.minimumTextHeight {
            request.minimumTextHeight = minHeight
        }

        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        do {
            try handler.perform([request])
        } catch {
            fputs("warning: failed to perform OCR: \(error.localizedDescription)\n", stderr)
            semaphore.signal()
        }

        // VNRecognizeTextRequest with completion handler is async
        // but perform() with the handler-based init blocks until completion calls back
        // so we don't actually need to wait — the results are populated synchronously
        // The semaphore is just a safety net.

        return result
    }

    // MARK: - PDF Support

    private static func imageURLs(for url: URL, dpi: CGFloat) -> [URL] {
        guard url.pathExtension.lowercased() == "pdf" else {
            return [url]
        }

        guard let pdfDoc = CGPDFDocument(url as CFURL) else {
            fputs("warning: cannot open PDF '\(url.lastPathComponent)'\n", stderr)
            return []
        }

        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("macocr-\(ProcessInfo.processInfo.processIdentifier)")
        try? FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.noneSkipLast.rawValue
        var urls = [URL]()

        for i in 1...pdfDoc.numberOfPages {
            guard let page = pdfDoc.page(at: i) else { continue }
            let mediaBox = page.getBoxRect(.mediaBox)
            let scale = dpi / 72.0
            let w = Int(mediaBox.width * scale)
            let h = Int(mediaBox.height * scale)

            guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8,
                                     bytesPerRow: 0, space: colorSpace, bitmapInfo: bitmapInfo) else { continue }
            ctx.interpolationQuality = .high
            ctx.setFillColor(.white)
            ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
            ctx.scaleBy(x: scale, y: scale)
            ctx.drawPDFPage(page)

            guard let image = ctx.makeImage() else { continue }
            let imageURL = tmpDir.appendingPathComponent("page-\(i).png")
            guard let dest = CGImageDestinationCreateWithURL(imageURL as CFURL, UTType.png.identifier as CFString, 1, nil) else { continue }
            CGImageDestinationAddImage(dest, image, nil)
            CGImageDestinationFinalize(dest)
            urls.append(imageURL)
        }

        return urls
    }
}
