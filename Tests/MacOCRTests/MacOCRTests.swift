import XCTest
@testable import MacOCRLib

final class OCREngineTests: XCTestCase {

    var fixturesURL: URL {
        Bundle.module.resourceURL!.appendingPathComponent("Fixtures")
    }

    func fixture(_ name: String) -> URL {
        fixturesURL.appendingPathComponent(name)
    }

    // MARK: - Basic OCR

    func testHelloWorld() {
        let result = OCREngine.recognize(url: fixture("hello.png"), options: .init())
        XCTAssertFalse(result.lines.isEmpty, "Should recognize text")
        let text = result.lines.map(\.text).joined(separator: " ")
        XCTAssertTrue(text.contains("Hello"), "Should contain 'Hello', got: \(text)")
        XCTAssertTrue(text.contains("World"), "Should contain 'World', got: \(text)")
    }

    func testEnglishSentence() {
        let result = OCREngine.recognize(url: fixture("english.png"), options: .init())
        let text = result.lines.map(\.text).joined(separator: " ")
        XCTAssertTrue(text.lowercased().contains("quick"), "Should contain 'quick', got: \(text)")
        XCTAssertTrue(text.lowercased().contains("fox"), "Should contain 'fox', got: \(text)")
    }

    func testNumbers() {
        let result = OCREngine.recognize(url: fixture("numbers.png"), options: .init())
        let text = result.lines.map(\.text).joined(separator: " ")
        XCTAssertTrue(text.contains("12345"), "Should contain '12345', got: \(text)")
        XCTAssertTrue(text.contains("99.99") || text.contains("99,99"), "Should contain price, got: \(text)")
    }

    func testGermanText() {
        let opts = OCREngine.Options(languages: ["de"])
        let result = OCREngine.recognize(url: fixture("german.png"), options: opts)
        let text = result.lines.map(\.text).joined(separator: " ")
        XCTAssertTrue(text.contains("Meister"), "Should contain 'Meister', got: \(text)")
    }

    func testClearText() {
        let result = OCREngine.recognize(url: fixture("clear.png"), options: .init())
        let text = result.lines.map(\.text).joined(separator: " ")
        XCTAssertTrue(text.uppercased().contains("CLEAR"), "Should contain 'CLEAR', got: \(text)")
    }

    // MARK: - Recognition Options

    func testFastMode() {
        let opts = OCREngine.Options(fast: true)
        let result = OCREngine.recognize(url: fixture("hello.png"), options: opts)
        let text = result.lines.map(\.text).joined(separator: " ")
        XCTAssertTrue(text.contains("Hello"), "Fast mode should still recognize 'Hello', got: \(text)")
    }

    func testLanguageSpecification() {
        let opts = OCREngine.Options(languages: ["en-US"])
        let result = OCREngine.recognize(url: fixture("english.png"), options: opts)
        XCTAssertFalse(result.lines.isEmpty, "Should recognize with explicit language")
    }

    func testAutoDetect() {
        let opts = OCREngine.Options(autoDetect: true)
        let result = OCREngine.recognize(url: fixture("hello.png"), options: opts)
        XCTAssertFalse(result.lines.isEmpty, "Auto-detect should still work")
    }

    func testNoCorrection() {
        let opts = OCREngine.Options(languageCorrection: false)
        let result = OCREngine.recognize(url: fixture("clear.png"), options: opts)
        XCTAssertFalse(result.lines.isEmpty, "Should recognize without correction")
    }

    func testMultipleCandidates() {
        let opts = OCREngine.Options(candidates: 3)
        let result = OCREngine.recognize(url: fixture("hello.png"), options: opts)
        // With candidates > 1, we may get more lines (multiple candidates per observation)
        XCTAssertFalse(result.lines.isEmpty, "Should return candidates")
    }

    // MARK: - Confidence and Bounds

    func testConfidenceScores() {
        let result = OCREngine.recognize(url: fixture("clear.png"), options: .init())
        for line in result.lines {
            XCTAssertGreaterThan(line.confidence, 0, "Confidence should be positive")
            XCTAssertLessThanOrEqual(line.confidence, 1.0, "Confidence should be <= 1.0")
        }
    }

    func testBoundingBoxes() {
        let result = OCREngine.recognize(url: fixture("hello.png"), options: .init())
        for line in result.lines {
            let bb = line.boundingBox
            XCTAssertGreaterThanOrEqual(bb.x, 0, "x should be >= 0")
            XCTAssertGreaterThanOrEqual(bb.y, 0, "y should be >= 0")
            XCTAssertGreaterThan(bb.width, 0, "width should be > 0")
            XCTAssertGreaterThan(bb.height, 0, "height should be > 0")
        }
    }

    // MARK: - Supported Languages

    func testListAccurateLanguages() {
        let langs = OCREngine.supportedLanguages(fast: false)
        XCTAssertFalse(langs.isEmpty, "Should have accurate languages")
        XCTAssertTrue(langs.contains("en-US"), "Should support English")
    }

    func testListFastLanguages() {
        let langs = OCREngine.supportedLanguages(fast: true)
        XCTAssertFalse(langs.isEmpty, "Should have fast languages")
        XCTAssertTrue(langs.contains("en-US"), "Should support English in fast mode")
    }

    // MARK: - File Result Metadata

    func testResultContainsFilename() {
        let result = OCREngine.recognize(url: fixture("hello.png"), options: .init())
        XCTAssertEqual(result.file, "hello.png")
    }

    // MARK: - Multiple Files

    func testMultipleFiles() {
        let files = ["hello.png", "english.png", "clear.png"]
        var results = [OCRResult]()
        for f in files {
            results.append(OCREngine.recognize(url: fixture(f), options: .init()))
        }
        XCTAssertEqual(results.count, 3)
        for result in results {
            XCTAssertFalse(result.lines.isEmpty)
        }
    }
}

// MARK: - Output Formatter Tests

final class OutputFormatterTests: XCTestCase {

    let sampleResult = OCRResult(
        file: "test.png",
        lines: [
            OCRResult.Line(text: "Hello World", confidence: 0.95, boundingBox: (x: 0.1, y: 0.2, width: 0.5, height: 0.1)),
            OCRResult.Line(text: "Second line", confidence: 0.88, boundingBox: (x: 0.1, y: 0.4, width: 0.4, height: 0.1)),
        ]
    )

    // MARK: - TXT Format

    func testTxtBasic() {
        let out = OutputFormatter.format([sampleResult], as: .txt, confidence: false, bounds: false)
        XCTAssertTrue(out.contains("Hello World\n"))
        XCTAssertTrue(out.contains("Second line\n"))
        XCTAssertFalse(out.contains("["))  // no confidence
        XCTAssertFalse(out.contains("("))  // no bounds
    }

    func testTxtWithConfidence() {
        let out = OutputFormatter.format([sampleResult], as: .txt, confidence: true, bounds: false)
        XCTAssertTrue(out.contains("[0.95]"))
        XCTAssertTrue(out.contains("[0.88]"))
    }

    func testTxtWithBounds() {
        let out = OutputFormatter.format([sampleResult], as: .txt, confidence: false, bounds: true)
        XCTAssertTrue(out.contains("(0.100,0.200,0.500,0.100)"))
    }

    func testTxtMultipleFiles() {
        let r2 = OCRResult(file: "other.png", lines: [
            OCRResult.Line(text: "Other text", confidence: 1.0, boundingBox: (x: 0, y: 0, width: 1, height: 1))
        ])
        let out = OutputFormatter.format([sampleResult, r2], as: .txt, confidence: false, bounds: false)
        XCTAssertTrue(out.contains("--- test.png ---"))
        XCTAssertTrue(out.contains("--- other.png ---"))
    }

    // MARK: - Markdown Format

    func testMdBasic() {
        let out = OutputFormatter.format([sampleResult], as: .md, confidence: false, bounds: false)
        XCTAssertTrue(out.contains("Hello World\n"))
        // Single file should NOT have header
        XCTAssertFalse(out.contains("## test.png"))
    }

    func testMdMultipleFiles() {
        let r2 = OCRResult(file: "b.png", lines: [
            OCRResult.Line(text: "B text", confidence: 1.0, boundingBox: (x: 0, y: 0, width: 1, height: 1))
        ])
        let out = OutputFormatter.format([sampleResult, r2], as: .md, confidence: false, bounds: false)
        XCTAssertTrue(out.contains("## test.png"))
        XCTAssertTrue(out.contains("## b.png"))
    }

    func testMdWithConfidence() {
        let out = OutputFormatter.format([sampleResult], as: .md, confidence: true, bounds: false)
        XCTAssertTrue(out.contains("`0.95`"))
    }

    // MARK: - JSON Format

    func testJsonSingleFile() {
        let out = OutputFormatter.format([sampleResult], as: .json, confidence: true, bounds: true)
        let data = out.data(using: .utf8)!
        let obj = try! JSONSerialization.jsonObject(with: data) as! [String: Any]
        XCTAssertEqual(obj["file"] as? String, "test.png")
        let lines = obj["lines"] as! [[String: Any]]
        XCTAssertEqual(lines.count, 2)
        XCTAssertEqual(lines[0]["text"] as? String, "Hello World")
        XCTAssertNotNil(lines[0]["confidence"])
        XCTAssertNotNil(lines[0]["bounds"])
    }

    func testJsonMultipleFiles() {
        let r2 = OCRResult(file: "b.png", lines: [
            OCRResult.Line(text: "B", confidence: 1.0, boundingBox: (x: 0, y: 0, width: 1, height: 1))
        ])
        let out = OutputFormatter.format([sampleResult, r2], as: .json, confidence: false, bounds: false)
        let data = out.data(using: .utf8)!
        let arr = try! JSONSerialization.jsonObject(with: data) as! [[String: Any]]
        XCTAssertEqual(arr.count, 2)
    }

    func testJsonWithoutMetadata() {
        let out = OutputFormatter.format([sampleResult], as: .json, confidence: false, bounds: false)
        let data = out.data(using: .utf8)!
        let obj = try! JSONSerialization.jsonObject(with: data) as! [String: Any]
        let lines = obj["lines"] as! [[String: Any]]
        XCTAssertNil(lines[0]["confidence"], "Should not include confidence when disabled")
        XCTAssertNil(lines[0]["bounds"], "Should not include bounds when disabled")
    }

    // MARK: - HTML Format

    func testHtmlStructure() {
        let out = OutputFormatter.format([sampleResult], as: .html, confidence: false, bounds: false)
        XCTAssertTrue(out.contains("<!DOCTYPE html>"))
        XCTAssertTrue(out.contains("ocr\u{1F9AB} 3000!"))
        XCTAssertTrue(out.contains("Hello World"))
        XCTAssertTrue(out.contains("</html>"))
    }

    func testHtmlWithConfidence() {
        let out = OutputFormatter.format([sampleResult], as: .html, confidence: true, bounds: false)
        XCTAssertTrue(out.contains("class=\"confidence\""))
        XCTAssertTrue(out.contains("0.95"))
    }

    func testHtmlWithBounds() {
        let out = OutputFormatter.format([sampleResult], as: .html, confidence: false, bounds: true)
        XCTAssertTrue(out.contains("class=\"bounds\""))
    }

    func testHtmlEscaping() {
        let xss = OCRResult(file: "x.png", lines: [
            OCRResult.Line(text: "<script>alert(1)</script>", confidence: 1.0,
                          boundingBox: (x: 0, y: 0, width: 1, height: 1))
        ])
        let out = OutputFormatter.format([xss], as: .html, confidence: false, bounds: false)
        XCTAssertFalse(out.contains("<script>"), "Should escape HTML")
        XCTAssertTrue(out.contains("&lt;script&gt;"))
    }

    // MARK: - Format Detection

    func testFormatFromExtension() {
        XCTAssertEqual(OutputFormat.fromExtension("txt"), .txt)
        XCTAssertEqual(OutputFormat.fromExtension("md"), .md)
        XCTAssertEqual(OutputFormat.fromExtension("json"), .json)
        XCTAssertEqual(OutputFormat.fromExtension("html"), .html)
        XCTAssertEqual(OutputFormat.fromExtension("htm"), .html)
        XCTAssertEqual(OutputFormat.fromExtension("markdown"), .md)
        XCTAssertEqual(OutputFormat.fromExtension("TXT"), .txt)
        XCTAssertNil(OutputFormat.fromExtension("pdf"))
        XCTAssertNil(OutputFormat.fromExtension(""))
    }
}

// MARK: - Progress Bar Tests

final class ProgressTests: XCTestCase {

    func testRainbowColors() {
        XCTAssertEqual(Rainbow.colors.count, 42)
        for c in Rainbow.colors {
            XCTAssertGreaterThanOrEqual(c.r, 0)
            XCTAssertLessThanOrEqual(c.r, 255)
            XCTAssertGreaterThanOrEqual(c.g, 0)
            XCTAssertLessThanOrEqual(c.g, 255)
            XCTAssertGreaterThanOrEqual(c.b, 0)
            XCTAssertLessThanOrEqual(c.b, 255)
        }
    }

    func testRainbowColorWraps() {
        let a = Rainbow.colorAt(0)
        let b = Rainbow.colorAt(42)
        XCTAssertEqual(a.r, b.r)
        XCTAssertEqual(a.g, b.g)
        XCTAssertEqual(a.b, b.b)
    }

    func testRainbowTextContainsANSI() {
        let text = Rainbow.rainbowText("Hi", offset: 0)
        XCTAssertTrue(text.contains("\u{1B}[38;2;"))
        XCTAssertTrue(text.contains("\u{1B}[0m"))
    }

    func testProgressBarRender() {
        let bar = ProgressBar(total: 10, width: 20, label: "TEST", style: .heavy)
        bar.current = 5
        bar.tick = 1
        let rendered = bar.render()
        XCTAssertTrue(rendered.contains("50%"), "Should show 50%, got: \(rendered)")
        XCTAssertTrue(rendered.contains("5/10"))
    }

    func testProgressBarZero() {
        let bar = ProgressBar(total: 10, width: 20, label: "X")
        bar.current = 0
        bar.tick = 0
        let rendered = bar.render()
        XCTAssertTrue(rendered.contains("0%"))
        XCTAssertTrue(rendered.contains("0/10"))
    }

    func testProgressBarComplete() {
        let bar = ProgressBar(total: 5, width: 20, label: "DONE")
        bar.current = 5
        bar.tick = 10
        let rendered = bar.render()
        XCTAssertTrue(rendered.contains("100%"))
        XCTAssertTrue(rendered.contains("5/5"))
    }

    func testSpinnerFrames() {
        // Should cycle through frames without crashing
        for i in 0..<100 {
            let f = Spinner.frame(tick: i)
            XCTAssertFalse(f.isEmpty)
        }
    }

    func testProgressDisplayNonTTY() {
        // In test context, stderr is not a TTY
        let display = ProgressDisplay()
        XCTAssertFalse(display.isTTY, "Should detect non-TTY in test")
        // Should not crash even when not a TTY
        display.update(status: "test")
        display.finish(message: "done")
    }

    func testProgressStyles() {
        let styles: [ProgressStyle] = [.heavy, .blocks, .arrows]
        for style in styles {
            let bar = ProgressBar(total: 10, width: 10, label: "S", style: style)
            bar.current = 5
            bar.tick = 1
            let rendered = bar.render()
            XCTAssertFalse(rendered.isEmpty)
        }
    }
}
