import Foundation

// MARK: - Rainbow Color Engine

public struct Rainbow {
    public static let colors: [(r: Int, g: Int, b: Int)] = {
        var c = [(Int, Int, Int)]()
        let steps = 42
        for i in 0..<steps {
            let hue = Double(i) / Double(steps)
            let (r, g, b) = hsvToRGB(h: hue, s: 1.0, v: 1.0)
            c.append((r, g, b))
        }
        return c
    }()

    static func hsvToRGB(h: Double, s: Double, v: Double) -> (Int, Int, Int) {
        let i = Int(h * 6) % 6
        let f = h * 6 - Double(Int(h * 6))
        let p = v * (1 - s)
        let q = v * (1 - f * s)
        let t = v * (1 - (1 - f) * s)
        let (r, g, b): (Double, Double, Double)
        switch i {
        case 0: (r, g, b) = (v, t, p)
        case 1: (r, g, b) = (q, v, p)
        case 2: (r, g, b) = (p, v, t)
        case 3: (r, g, b) = (p, q, v)
        case 4: (r, g, b) = (t, p, v)
        default: (r, g, b) = (v, p, q)
        }
        return (Int(r * 255), Int(g * 255), Int(b * 255))
    }

    public static func fg(_ text: String, r: Int, g: Int, b: Int) -> String {
        "\u{1B}[38;2;\(r);\(g);\(b)m\(text)\u{1B}[0m"
    }

    static func bg(_ text: String, r: Int, g: Int, b: Int) -> String {
        "\u{1B}[48;2;\(r);\(g);\(b)m\(text)\u{1B}[0m"
    }

    public static func colorAt(_ offset: Int) -> (r: Int, g: Int, b: Int) {
        colors[((offset % colors.count) + colors.count) % colors.count]
    }

    public static func rainbowText(_ text: String, offset: Int = 0) -> String {
        var result = ""
        for (i, ch) in text.enumerated() {
            let c = colorAt(offset + i)
            result += fg(String(ch), r: c.r, g: c.g, b: c.b)
        }
        return result
    }
}

// MARK: - Progress Bar Renderer

public struct ProgressStyle {
    public let filled: Character
    public let partial: Character
    public let empty: Character
    public let leftCap: String
    public let rightCap: String

    public static let heavy   = ProgressStyle(filled: "█", partial: "▓", empty: "░", leftCap: "┃", rightCap: "┃")
    public static let blocks  = ProgressStyle(filled: "█", partial: "▒", empty: "░", leftCap: "▐", rightCap: "▌")
    public static let arrows  = ProgressStyle(filled: "▸", partial: "▹", empty: "·", leftCap: "«", rightCap: "»")
}

public class ProgressBar {
    public let total: Int
    public let width: Int
    public let label: String
    public let style: ProgressStyle
    public var current: Int = 0
    public var tick: Int = 0

    public init(total: Int, width: Int = 40, label: String = "", style: ProgressStyle = .heavy) {
        self.total = max(total, 1)
        self.width = width
        self.label = label
        self.style = style
    }

    public func render() -> String {
        let fraction = Double(current) / Double(total)
        let filledCount = Int(fraction * Double(width))
        let partialCount = (filledCount < width) ? 1 : 0
        let emptyCount = max(0, width - filledCount - partialCount)

        var bar = ""
        // Rainbow-colored filled section
        for i in 0..<filledCount {
            let c = Rainbow.colorAt(tick + i * 2)
            bar += Rainbow.fg(String(style.filled), r: c.r, g: c.g, b: c.b)
        }
        // Partial block
        if partialCount > 0 {
            let c = Rainbow.colorAt(tick + filledCount * 2)
            bar += Rainbow.fg(String(style.partial), r: c.r, g: c.g, b: c.b)
        }
        // Empty section with dim color
        bar += Rainbow.fg(String(repeating: style.empty, count: emptyCount), r: 60, g: 60, b: 60)

        let pct = Int(fraction * 100)
        let pctStr = String(format: "%3d%%", pct)
        let pctColor = Rainbow.colorAt(tick + 10)
        let coloredPct = Rainbow.fg(pctStr, r: pctColor.r, g: pctColor.g, b: pctColor.b)

        let capL = Rainbow.fg(style.leftCap, r: 180, g: 180, b: 180)
        let capR = Rainbow.fg(style.rightCap, r: 180, g: 180, b: 180)

        let labelStr = label.isEmpty ? "" : " \(Rainbow.rainbowText(label, offset: tick))"

        return "\(labelStr) \(capL)\(bar)\(capR) \(coloredPct) \(current)/\(total)"
    }
}

// MARK: - Spinner

public struct Spinner {
    public static let frames = ["⠋","⠙","⠹","⠸","⠼","⠴","⠦","⠧","⠇","⠏"]
    public static let sparkles = ["✦","✧","✦","✧","★","☆","★","☆","✦","✧"]

    public static func frame(tick: Int) -> String {
        let f = frames[tick % frames.count]
        let c = Rainbow.colorAt(tick * 3)
        return Rainbow.fg(f, r: c.r, g: c.g, b: c.b)
    }

    static func sparkle(tick: Int) -> String {
        let f = sparkles[tick % sparkles.count]
        let c = Rainbow.colorAt(tick * 5 + 20)
        return Rainbow.fg(f, r: c.r, g: c.g, b: c.b)
    }
}

// MARK: - Multi-Progress Display

public class ProgressDisplay {
    public let isTTY: Bool
    public var bars: [ProgressBar] = []
    public var statusLine: String = ""
    public var tick: Int = 0
    public var lineCount: Int = 0

    public init() {
        self.isTTY = isatty(fileno(stderr)) != 0
    }

    public func addBar(_ bar: ProgressBar) {
        bars.append(bar)
    }

    public func update(status: String = "") {
        guard isTTY else { return }
        tick += 1
        for bar in bars { bar.tick = tick }
        statusLine = status
        render()
    }

    func render() {
        // Move cursor up to overwrite previous output
        if lineCount > 0 {
            fputs("\u{1B}[\(lineCount)A\r", stderr)
        }

        var output = ""
        let sep = Rainbow.rainbowText(String(repeating: "━", count: 50), offset: tick)
        output += "\(sep)\n"

        for bar in bars {
            output += "\(bar.render())\n"
        }

        if !statusLine.isEmpty {
            let spin = Spinner.frame(tick: tick)
            let spark = Spinner.sparkle(tick: tick)
            output += "  \(spin) \(spark) \(Rainbow.rainbowText(statusLine, offset: tick + 5)) \(spark) \(spin)\n"
        }

        output += "\(sep)\n"

        // Count lines for next overwrite
        lineCount = output.filter { $0 == "\n" }.count

        fputs(output, stderr)
    }

    public func finish(message: String) {
        guard isTTY else { return }
        // Final render
        tick += 1
        for bar in bars { bar.tick = tick }

        if lineCount > 0 {
            fputs("\u{1B}[\(lineCount)A\r", stderr)
        }

        var output = ""
        let sep = Rainbow.rainbowText(String(repeating: "━", count: 50), offset: tick)
        output += "\(sep)\n"
        for bar in bars {
            output += "\(bar.render())\n"
        }

        let banner = rainbowBanner(message)
        output += "\(banner)\n"
        output += "\(sep)\n"

        lineCount = output.filter { $0 == "\n" }.count
        fputs(output, stderr)
    }

    func rainbowBanner(_ text: String) -> String {
        let padded = "  ✨ \(text) ✨  "
        return "  " + Rainbow.rainbowText(padded, offset: tick)
    }
}
