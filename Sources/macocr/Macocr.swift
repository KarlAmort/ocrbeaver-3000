import ArgumentParser
import Foundation

// MARK: - Colored Help Theme

enum HelpTheme {
    static let reset   = "\u{1B}[0m"
    static let bold    = "\u{1B}[1m"
    static let dim     = "\u{1B}[2m"
    static let cyan    = "\u{1B}[36m"
    static let yellow  = "\u{1B}[33m"
    static let green   = "\u{1B}[32m"
    static let magenta = "\u{1B}[35m"
    static let blue    = "\u{1B}[34m"
    static let white   = "\u{1B}[37m"
    static let red     = "\u{1B}[31m"
}

public struct Macocr: ParsableCommand {
    public static let configuration = CommandConfiguration(
        commandName: "macocr",
        abstract: "ocr\u{1F9AB} 3000! — OCR for macOS powered by Apple Vision",
        discussion: customHelp(),
        version: "3000.0.1"
    )

    public init() {}

    // MARK: — Recognition

    @Flag(name: .shortAndLong, help: "Use fast (lower quality) recognition instead of accurate.")
    public var fast = false

    @Option(name: .shortAndLong, help: "Recognition languages in priority order (e.g. -l en -l de).")
    public var languages: [String] = []

    @Flag(name: .shortAndLong, help: "Automatically detect document language.")
    public var autoDetect = false

    @Flag(name: .long, help: "Disable language correction.")
    public var noCorrection = false

    @Option(name: .shortAndLong, help: "Custom words to supplement the dictionary.")
    public var words: [String] = []

    @Option(name: .long, help: "Minimum text height relative to image (0.0-1.0).")
    public var minHeight: Float?

    @Option(name: [.customShort("n"), .long], help: "Number of recognition candidates per line (default: 1).")
    public var candidates: Int = 1

    // MARK: — Output

    @Option(name: .shortAndLong, help: "Output file (format auto-detected from extension: txt/md/json/html).")
    public var output: String?

    @Option(name: .long, help: "Explicit output format (overrides extension detection).")
    public var format: OutputFormat?

    @Flag(name: .shortAndLong, help: "Include confidence scores in output.")
    public var confidence = false

    @Flag(name: .shortAndLong, help: "Include bounding boxes in output.")
    public var bounds = false

    // MARK: — PDF

    @Option(name: .long, help: "DPI for PDF rasterization (default: 200).")
    public var dpi: Int = 200

    // MARK: — Info

    @Flag(name: .long, help: "List supported recognition languages.")
    public var listLanguages = false

    // MARK: — Files

    @Argument(help: "Image or PDF files to process.",
              completion: .file(extensions: ["jpg","jpeg","png","tiff","heic","pdf","bmp","gif"]))
    public var files: [String] = []

    // MARK: — Run

    public mutating func validate() throws {
        if !listLanguages && files.isEmpty {
            throw ValidationError("Provide at least one file, or use --list-languages.")
        }
        if candidates < 1 {
            throw ValidationError("--candidates must be at least 1.")
        }
        if let h = minHeight, (h < 0 || h > 1) {
            throw ValidationError("--min-height must be between 0.0 and 1.0.")
        }
    }

    public mutating func run() throws {
        // --list-languages
        if listLanguages {
            printLanguages()
            return
        }

        let opts = OCREngine.Options(
            fast: fast,
            languages: languages,
            autoDetect: autoDetect,
            languageCorrection: !noCorrection,
            customWords: words,
            minimumTextHeight: minHeight,
            candidates: candidates,
            dpi: CGFloat(dpi)
        )

        let display = ProgressDisplay()
        let overallBar = ProgressBar(total: files.count, width: 40, label: "OVERALL", style: .heavy)
        let detailBar  = ProgressBar(total: files.count, width: 40, label: "FILES", style: .blocks)
        let qualityBar = ProgressBar(total: 100, width: 40, label: "QUALITY", style: .arrows)
        display.addBar(overallBar)
        display.addBar(detailBar)
        display.addBar(qualityBar)

        var results = [OCRResult]()

        for (i, file) in files.enumerated() {
            let url = URL(fileURLWithPath: file)

            // Animate the progress
            overallBar.current = i
            detailBar.current = i
            display.update(status: "Processing \(url.lastPathComponent)...")

            // Small animation burst
            if display.isTTY {
                for _ in 0..<3 {
                    display.update(status: "Processing \(url.lastPathComponent)...")
                    Thread.sleep(forTimeInterval: 0.05)
                }
            }

            let result = OCREngine.recognize(url: url, options: opts)
            results.append(result)

            // Update quality bar with average confidence
            let avgConf = result.lines.isEmpty ? 0 : result.lines.map { $0.confidence }.reduce(0, +) / Float(result.lines.count)
            qualityBar.current = Int(avgConf * 100)

            overallBar.current = i + 1
            detailBar.current = i + 1
            display.update(status: "Done: \(url.lastPathComponent) (\(result.lines.count) lines)")

            if display.isTTY {
                Thread.sleep(forTimeInterval: 0.04)
            }
        }

        display.finish(message: "ocr\u{1F9AB} 3000! COMPLETE — \(results.flatMap { $0.lines }.count) lines from \(files.count) file(s)")

        // Determine format
        let fmt = resolveFormat()

        // Format output
        let text = OutputFormatter.format(results, as: fmt, confidence: confidence, bounds: bounds)

        // Write to file or stdout
        if let outputPath = output {
            try text.write(toFile: outputPath, atomically: true, encoding: .utf8)
            fputs(Rainbow.rainbowText("  ✨ Written to \(outputPath)\n", offset: 0), stderr)
        } else {
            print(text, terminator: "")
        }
    }

    // MARK: — Helpers

    func resolveFormat() -> OutputFormat {
        // Explicit --format wins
        if let f = format { return f }
        // Auto-detect from output file extension
        if let outputPath = output {
            let ext = URL(fileURLWithPath: outputPath).pathExtension
            if let f = OutputFormat.fromExtension(ext) { return f }
        }
        // Default
        return .txt
    }

    func printLanguages() {
        let header = Rainbow.rainbowText("  ocr\u{1F9AB} 3000! — Supported Recognition Languages", offset: 0)
        fputs("\(header)\n\n", stderr)

        for mode in ["accurate", "fast"] {
            let isFast = mode == "fast"
            let langs = OCREngine.supportedLanguages(fast: isFast)
            let modeLabel = isFast
                ? "\(HelpTheme.yellow)FAST\(HelpTheme.reset)"
                : "\(HelpTheme.green)ACCURATE\(HelpTheme.reset)"
            fputs("  \(HelpTheme.bold)\(modeLabel)\(HelpTheme.reset)\n", stderr)
            for lang in langs {
                fputs("    \(HelpTheme.cyan)\(lang)\(HelpTheme.reset)\n", stderr)
            }
            fputs("\n", stderr)
        }
    }

    // MARK: — Custom Help

    static func customHelp() -> String {
        let c = HelpTheme.self
        return """
        \(c.bold)\(c.cyan)━━━ RECOGNITION ━━━\(c.reset)
          \(c.green)-f\(c.reset), \(c.green)--fast\(c.reset)              Use fast recognition (lower quality)
          \(c.green)-l\(c.reset), \(c.green)--languages\(c.reset)         Set languages: \(c.dim)-l en -l de\(c.reset)
          \(c.green)-a\(c.reset), \(c.green)--auto-detect\(c.reset)       Auto-detect document language
          \(c.green)--no-correction\(c.reset)         Disable language correction
          \(c.green)-w\(c.reset), \(c.green)--words\(c.reset)             Custom dictionary words
          \(c.green)--min-height\(c.reset)            Minimum text height (0.0–1.0)
          \(c.green)-n\(c.reset), \(c.green)--candidates\(c.reset)        Candidates per line (default: 1)

        \(c.bold)\(c.magenta)━━━ OUTPUT ━━━\(c.reset)
          \(c.green)-o\(c.reset), \(c.green)--output\(c.reset) \(c.dim)<file>\(c.reset)      Write to file (format from extension)
          \(c.green)--format\(c.reset) \(c.dim)<fmt>\(c.reset)          Force format: txt, md, json, html
          \(c.green)-c\(c.reset), \(c.green)--confidence\(c.reset)        Include confidence scores
          \(c.green)-b\(c.reset), \(c.green)--bounds\(c.reset)            Include bounding boxes

        \(c.bold)\(c.yellow)━━━ PDF ━━━\(c.reset)
          \(c.green)--dpi\(c.reset) \(c.dim)<int>\(c.reset)             PDF rasterization DPI (default: 200)

        \(c.bold)\(c.blue)━━━ INFO ━━━\(c.reset)
          \(c.green)--list-languages\(c.reset)        Show supported languages
          \(c.green)--version\(c.reset)               Show version
          \(c.green)-h\(c.reset), \(c.green)--help\(c.reset)              Show this help

        \(c.bold)\(c.red)━━━ EXAMPLES ━━━\(c.reset)
          \(c.dim)# OCR a photo to stdout\(c.reset)
          macocr photo.jpg

          \(c.dim)# OCR to JSON with confidence scores\(c.reset)
          macocr scan.png -o results.json -c

          \(c.dim)# Fast OCR on German PDF, output as Markdown\(c.reset)
          macocr document.pdf -f -l de -o out.md

          \(c.dim)# Multiple files with auto-language detection\(c.reset)
          macocr *.png -a --format json > all.json

          \(c.dim)# Custom dictionary for domain-specific terms\(c.reset)
          macocr receipt.jpg -w "IBAN" -w "BIC" -w "USt-IdNr"
        """
    }
}

// MARK: - OutputFormat ArgumentParser conformance

extension OutputFormat: ExpressibleByArgument {
    public init?(argument: String) {
        self.init(rawValue: argument.lowercased())
    }
}
