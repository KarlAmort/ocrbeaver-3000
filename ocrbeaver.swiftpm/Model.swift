import CoreGraphics
import Foundation

public enum Quality: String, Codable, CaseIterable, Sendable {
    case accurate
    case fast
}

public struct Options: Codable, Equatable, Sendable {
    public var quality: Quality
    public var languages: [String]
    public var automatic: Bool
    public var correction: Bool
    public var words: [String]
    public var minimum: Float
    public var candidates: Int
    public var dpi: CGFloat
    public var barcodes: Bool
    public var structure: Bool

    public init(
        quality: Quality = .accurate,
        languages: [String] = [],
        automatic: Bool = true,
        correction: Bool = true,
        words: [String] = [],
        minimum: Float = 0.01,
        candidates: Int = 1,
        dpi: CGFloat = 200,
        barcodes: Bool = true,
        structure: Bool = true
    ) {
        self.quality = quality
        self.languages = languages
        self.automatic = automatic
        self.correction = correction
        self.words = words
        self.minimum = minimum
        self.candidates = candidates
        self.dpi = dpi
        self.barcodes = barcodes
        self.structure = structure
    }
}

public struct Bounds: Codable, Equatable, Sendable {
    public var x: CGFloat
    public var y: CGFloat
    public var width: CGFloat
    public var height: CGFloat

    public init(_ rect: CGRect) {
        x = rect.minX
        y = rect.minY
        width = rect.width
        height = rect.height
    }

    public var rect: CGRect {
        CGRect(x: x, y: y, width: width, height: height)
    }
}

public struct Candidate: Codable, Equatable, Sendable {
    public var text: String
    public var confidence: Float

    public init(text: String, confidence: Float) {
        self.text = text
        self.confidence = confidence
    }
}

public struct Line: Codable, Equatable, Sendable {
    public var text: String
    public var confidence: Float
    public var bounds: Bounds
    public var candidates: [Candidate]
    public var languages: [String]
    public var direction: String?
    public var title: Bool
    public var wrap: Bool?

    public init(
        text: String,
        confidence: Float,
        bounds: Bounds,
        candidates: [Candidate] = [],
        languages: [String] = [],
        direction: String? = nil,
        title: Bool = false,
        wrap: Bool? = nil
    ) {
        self.text = text
        self.confidence = confidence
        self.bounds = bounds
        self.candidates = candidates
        self.languages = languages
        self.direction = direction
        self.title = title
        self.wrap = wrap
    }
}

public struct Page: Codable, Equatable, Sendable {
    public var index: Int
    public var width: CGFloat
    public var height: CGFloat
    public var lines: [Line]
    public var title: String?
    public var paragraphs: [String]
    public var lists: [[String]]
    public var tables: [[[String]]]
    public var barcodes: [String]
    public var detected: [String]

    public init(
        index: Int,
        width: CGFloat,
        height: CGFloat,
        lines: [Line],
        title: String? = nil,
        paragraphs: [String] = [],
        lists: [[String]] = [],
        tables: [[[String]]] = [],
        barcodes: [String] = [],
        detected: [String] = []
    ) {
        self.index = index
        self.width = width
        self.height = height
        self.lines = lines
        self.title = title
        self.paragraphs = paragraphs
        self.lists = lists
        self.tables = tables
        self.barcodes = barcodes
        self.detected = detected
    }
}

public struct Scan: Codable, Equatable, Sendable {
    public var file: String
    public var pages: [Page]

    public init(file: String, pages: [Page]) {
        self.file = file
        self.pages = pages
    }
}
