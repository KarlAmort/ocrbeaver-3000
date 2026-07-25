import Foundation

public enum Format {
    public static func text(_ result: Scan) -> String {
        result.pages
            .map { $0.lines.map(\.text).joined(separator: "\n") }
            .joined(separator: "\n\n")
            .appending("\n")
    }

    public static func markdown(_ result: Scan) -> String {
        var pages: [String] = []
        for page in result.pages {
            var parts: [String] = []
            if let title = page.title, !title.isEmpty {
                parts.append("# \(title)")
            }
            if page.paragraphs.isEmpty {
                parts.append(page.lines.map(\.text).joined(separator: "\n"))
            } else {
                parts.append(contentsOf: page.paragraphs)
            }
            for list in page.lists where !list.isEmpty {
                parts.append(list.map { "- \($0)" }.joined(separator: "\n"))
            }
            for table in page.tables where !table.isEmpty {
                let width = table.map(\.count).max() ?? 0
                guard width > 0 else { continue }
                let rows = table.map { $0 + Array(repeating: "", count: width - $0.count) }
                var lines = rows.map { "| " + $0.map(escape).joined(separator: " | ") + " |" }
                lines.insert("| " + Array(repeating: "---", count: width).joined(separator: " | ") + " |", at: min(1, lines.count))
                parts.append(lines.joined(separator: "\n"))
            }
            pages.append(parts.filter { !$0.isEmpty }.joined(separator: "\n\n"))
        }
        return pages.joined(separator: "\n\n---\n\n").appending("\n")
    }

    public static func json(_ result: Scan) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return String(decoding: try encoder.encode(result), as: UTF8.self).appending("\n")
    }

    private static func escape(_ text: String) -> String {
        text.replacingOccurrences(of: "|", with: "\\|")
            .replacingOccurrences(of: "\n", with: "<br>")
    }
}
