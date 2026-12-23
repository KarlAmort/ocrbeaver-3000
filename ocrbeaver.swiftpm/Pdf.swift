import CoreGraphics
import CoreText
import Foundation

public enum Pdf {
    public typealias Progress = @Sendable (Int, Int) async -> Void

    public static func run(
        _ input: URL,
        _ output: URL,
        options: Options = Options(),
        progress: Progress? = nil
    ) async throws -> Scan {
        guard let document = CGPDFDocument(input as CFURL) else {
            throw Failure.pdf(input)
        }
        guard let consumer = CGDataConsumer(url: output as CFURL),
              let context = CGContext(consumer: consumer, mediaBox: nil, nil) else {
            throw Failure.write(output)
        }
        var pages: [Page] = []
        for index in 1...document.numberOfPages {
            guard let source = document.page(at: index) else {
                throw Failure.page(index)
            }
            let box = source.getBoxRect(.mediaBox)
            let image = try render(source, box: box, dpi: options.dpi)
            let page = try await Ocr.scan(
                image,
                index: index,
                size: box.size,
                options: options
            )
            write(source, page: page, box: box, context: context)
            pages.append(page)
            await progress?(index, document.numberOfPages)
        }
        context.closePDF()
        return Scan(file: input.lastPathComponent, pages: pages)
    }

    private static func render(_ page: CGPDFPage, box: CGRect, dpi: CGFloat) throws -> CGImage {
        let scale = max(dpi, 72) / 72
        let width = max(Int(ceil(box.width * scale)), 1)
        let height = max(Int(ceil(box.height * scale)), 1)
        let space = CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: space,
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ) else {
            throw Failure.page(page.pageNumber)
        }
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.interpolationQuality = .high
        context.scaleBy(x: scale, y: scale)
        context.translateBy(x: -box.minX, y: -box.minY)
        context.drawPDFPage(page)
        guard let image = context.makeImage() else {
            throw Failure.page(page.pageNumber)
        }
        return image
    }

    private static func write(
        _ source: CGPDFPage,
        page: Page,
        box: CGRect,
        context: CGContext
    ) {
        var media = box
        let data = Data(bytes: &media, count: MemoryLayout<CGRect>.size)
        context.beginPDFPage([kCGPDFContextMediaBox as String: data as CFData] as CFDictionary)
        context.saveGState()
        context.drawPDFPage(source)
        context.restoreGState()
        for line in page.lines {
            write(line, box: box, context: context)
        }
        context.endPDFPage()
    }

    private static func write(_ line: Line, box: CGRect, context: CGContext) {
        let normalized = line.bounds.rect
        let rect = CGRect(
            x: box.minX + normalized.minX * box.width,
            y: box.minY + normalized.minY * box.height,
            width: normalized.width * box.width,
            height: normalized.height * box.height
        )
        guard rect.width > 0, rect.height > 0, !line.text.isEmpty else { return }
        let font = CTFontCreateWithName("Helvetica" as CFString, max(rect.height * 0.8, 1), nil)
        let attributed = CFAttributedStringCreate(
            nil,
            line.text as CFString,
            [kCTFontAttributeName as String: font] as CFDictionary
        )!
        let text = CTLineCreateWithAttributedString(attributed)
        var ascent: CGFloat = 0
        var descent: CGFloat = 0
        var leading: CGFloat = 0
        let width = CGFloat(CTLineGetTypographicBounds(text, &ascent, &descent, &leading))
        guard width > 0 else { return }
        context.saveGState()
        context.setTextDrawingMode(.invisible)
        context.textMatrix = .identity
        context.translateBy(x: rect.minX, y: rect.minY)
        context.scaleBy(x: rect.width / width, y: 1)
        context.textPosition = CGPoint(
            x: 0,
            y: max((rect.height - ascent - descent) / 2 + descent, 0)
        )
        CTLineDraw(text, context)
        context.restoreGState()
    }
}
