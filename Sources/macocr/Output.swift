import Foundation

// MARK: - OCR Result Model

public struct OCRResult {
    public struct Line {
        public let text: String
        public let confidence: Float
        public let boundingBox: (x: Double, y: Double, width: Double, height: Double)

        public init(text: String, confidence: Float, boundingBox: (x: Double, y: Double, width: Double, height: Double)) {
            self.text = text
            self.confidence = confidence
            self.boundingBox = boundingBox
        }
    }

    public let file: String
    public let lines: [Line]

    public init(file: String, lines: [Line]) {
        self.file = file
        self.lines = lines
    }
}

// MARK: - Output Format

public enum OutputFormat: String, CaseIterable {
    case txt, md, json, html

    public static func fromExtension(_ ext: String) -> OutputFormat? {
        switch ext.lowercased() {
        case "txt": return .txt
        case "md", "markdown": return .md
        case "json": return .json
        case "html", "htm": return .html
        default: return nil
        }
    }
}

// MARK: - Formatters

public struct OutputFormatter {

    public static func format(_ results: [OCRResult], as fmt: OutputFormat, confidence: Bool, bounds: Bool) -> String {
        switch fmt {
        case .txt:  return formatTxt(results, confidence: confidence, bounds: bounds)
        case .md:   return formatMd(results, confidence: confidence, bounds: bounds)
        case .json: return formatJSON(results, confidence: confidence, bounds: bounds)
        case .html: return formatHTML(results, confidence: confidence, bounds: bounds)
        }
    }

    // MARK: Plain Text

    static func formatTxt(_ results: [OCRResult], confidence: Bool, bounds: Bool) -> String {
        var out = ""
        for (i, result) in results.enumerated() {
            if results.count > 1 {
                if i > 0 { out += "\n" }
                out += "--- \(result.file) ---\n"
            }
            for line in result.lines {
                out += line.text
                if confidence {
                    out += String(format: " [%.2f]", line.confidence)
                }
                if bounds {
                    let b = line.boundingBox
                    out += String(format: " (%.3f,%.3f,%.3f,%.3f)", b.x, b.y, b.width, b.height)
                }
                out += "\n"
            }
        }
        return out
    }

    // MARK: Markdown

    static func formatMd(_ results: [OCRResult], confidence: Bool, bounds: Bool) -> String {
        var out = ""
        for (i, result) in results.enumerated() {
            if results.count > 1 {
                if i > 0 { out += "\n---\n\n" }
                out += "## \(result.file)\n\n"
            }
            for line in result.lines {
                out += line.text
                if confidence {
                    out += String(format: " `%.2f`", line.confidence)
                }
                if bounds {
                    let b = line.boundingBox
                    out += String(format: " `(%.3f,%.3f,%.3f,%.3f)`", b.x, b.y, b.width, b.height)
                }
                out += "\n"
            }
        }
        return out
    }

    // MARK: JSON

    static func formatJSON(_ results: [OCRResult], confidence: Bool, bounds: Bool) -> String {
        var root = [[String: Any]]()
        for result in results {
            var entry = [String: Any]()
            entry["file"] = result.file
            var linesArr = [[String: Any]]()
            for line in result.lines {
                var obj = [String: Any]()
                obj["text"] = line.text
                if confidence {
                    obj["confidence"] = Double(String(format: "%.4f", line.confidence))
                }
                if bounds {
                    let b = line.boundingBox
                    obj["bounds"] = ["x": b.x, "y": b.y, "width": b.width, "height": b.height]
                }
                linesArr.append(obj)
            }
            entry["lines"] = linesArr
            root.append(entry)
        }

        // Single file: unwrap array
        let obj: Any = results.count == 1 ? root[0] : root
        if let data = try? JSONSerialization.data(withJSONObject: obj, options: [.prettyPrinted, .sortedKeys]),
           let str = String(data: data, encoding: .utf8) {
            return str + "\n"
        }
        return "{}\n"
    }

    // MARK: HTML

    static func formatHTML(_ results: [OCRResult], confidence: Bool, bounds: Bool) -> String {
        var out = """
        <!DOCTYPE html>
        <html lang="en">
        <head>
        <meta charset="utf-8">
        <title>ocr\u{1F9AB} 3000!</title>
        <style>
        :root { color-scheme: light dark; }
        body {
            font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", system-ui, sans-serif;
            max-width: 48rem; margin: 2rem auto; padding: 0 1rem;
            line-height: 1.6; color: #1a1a1a; background: #fff;
        }
        @media (prefers-color-scheme: dark) {
            body { color: #e0e0e0; background: #1a1a1a; }
            .file-header { border-color: #444; }
            .confidence { color: #8ab4f8; }
            .bounds { color: #81c784; }
        }
        h1 { font-size: 1.5rem; }
        h2 { font-size: 1.2rem; border-bottom: 1px solid #ddd; padding-bottom: 0.3rem; }
        .line { margin: 0.25rem 0; }
        .confidence { color: #1a73e8; font-size: 0.85em; margin-left: 0.5em; }
        .bounds { color: #2e7d32; font-size: 0.8em; margin-left: 0.5em; font-family: monospace; }
        </style>
        </head>
        <body>
        <h1>ocr\u{1F9AB} 3000!</h1>

        """

        for result in results {
            if results.count > 1 {
                out += "<h2>\(escapeHTML(result.file))</h2>\n"
            }
            for line in result.lines {
                out += "<p class=\"line\">\(escapeHTML(line.text))"
                if confidence {
                    out += String(format: "<span class=\"confidence\">%.2f</span>", line.confidence)
                }
                if bounds {
                    let b = line.boundingBox
                    out += String(format: "<span class=\"bounds\">(%.3f,%.3f,%.3f,%.3f)</span>", b.x, b.y, b.width, b.height)
                }
                out += "</p>\n"
            }
        }

        out += "</body>\n</html>\n"
        return out
    }

    static func escapeHTML(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;")
         .replacingOccurrences(of: "<", with: "&lt;")
         .replacingOccurrences(of: ">", with: "&gt;")
         .replacingOccurrences(of: "\"", with: "&quot;")
    }
}
