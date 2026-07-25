import ArgumentParser
import Foundation
import OCRBeaver

@main
struct Command: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "ocrbeaver",
        abstract: "Apple Vision OCR",
        version: "3000.1"
    )

    @Flag(name: .long)
    var fast = false

    @Option(name: .long)
    var languages: [String] = []

    @Flag(name: .long, inversion: .prefixedNo)
    var automatic = true

    @Flag(name: .long, inversion: .prefixedNo)
    var correction = true

    @Option(name: .long)
    var words: [String] = []

    @Option(name: .long)
    var minimum: Float = 0.01

    @Option(name: .long)
    var candidates = 1

    @Option(name: .long)
    var dpi = 200.0

    @Flag(name: .long, inversion: .prefixedNo)
    var structure = true

    @Flag(name: .long, inversion: .prefixedNo)
    var barcodes = true

    @Option(name: .shortAndLong)
    var output: String?

    @Option(name: .long)
    var format: Kind = .markdown

    @Flag(name: .long)
    var list = false

    @Argument
    var input: String?

    mutating func validate() throws {
        if !list && input == nil {
            throw ValidationError("input")
        }
        if !(1...10).contains(candidates) {
            throw ValidationError("candidates: 1...10")
        }
        if !(0...1).contains(minimum) {
            throw ValidationError("minimum: 0...1")
        }
        if dpi < 72 {
            throw ValidationError("dpi: >= 72")
        }
    }

    mutating func run() async throws {
        let quality: Quality = fast ? .fast : .accurate
        if list {
            print(Ocr.languages(quality).joined(separator: "\n"))
            return
        }
        let options = Options(
            quality: quality,
            languages: languages,
            automatic: automatic,
            correction: correction,
            words: words,
            minimum: minimum,
            candidates: candidates,
            dpi: dpi,
            barcodes: barcodes,
            structure: structure
        )
        let input = URL(fileURLWithPath: input!)
        let result: Scan
        if input.pathExtension.lowercased() == "pdf" {
            let destination = output
                .map(URL.init(fileURLWithPath:))
                .flatMap { $0.pathExtension.lowercased() == "pdf" ? $0 : nil }
            let searchable = destination ??
                FileManager.default.temporaryDirectory.appending(path: UUID().uuidString).appendingPathExtension("pdf")
            result = try await Pdf.run(input, searchable, options: options)
            if destination != nil {
                return
            }
            try? FileManager.default.removeItem(at: searchable)
        } else {
            result = try await Ocr.run(input, options: options)
        }
        let value = try format.render(result)
        if let output {
            try value.write(toFile: output, atomically: true, encoding: .utf8)
        } else {
            print(value, terminator: "")
        }
    }
}

enum Kind: String, CaseIterable, ExpressibleByArgument {
    case text
    case markdown
    case json

    func render(_ result: Scan) throws -> String {
        switch self {
        case .text: Format.text(result)
        case .markdown: Format.markdown(result)
        case .json: try Format.json(result)
        }
    }
}
