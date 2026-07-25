import CoreGraphics
import Foundation
import OCRBeaver
import Testing

@Test
func bounds() {
    let value = Bounds(CGRect(x: 0.1, y: 0.2, width: 0.3, height: 0.4))
    #expect(value.rect == CGRect(x: 0.1, y: 0.2, width: 0.3, height: 0.4))
}

@Test
func markdown() {
    let result = fixture()
    let value = Format.markdown(result)
    #expect(value.contains("# Title"))
    #expect(value.contains("- first"))
    #expect(value.contains("| A | B |"))
    #expect(value.contains("| --- | --- |"))
}

@Test
func json() throws {
    let value = try Format.json(fixture())
    let data = try #require(value.data(using: .utf8))
    let decoded = try JSONDecoder().decode(Scan.self, from: data)
    #expect(decoded == fixture())
}

@Test
func text() {
    #expect(Format.text(fixture()) == "Title\nBody\n")
}

@Test
func vision() async throws {
    let url = try #require(Bundle.module.url(forResource: "hello", withExtension: "png", subdirectory: "Fixtures"))
    let result = try await Ocr.run(url, options: Options(structure: false))
    let value = Format.text(result)
    #expect(value.contains("Hello"))
    #expect(value.contains("World"))
    #expect(result.pages.first?.lines.allSatisfy { $0.bounds.width > 0 && $0.bounds.height > 0 } == true)
}

@Test
func documents() async throws {
    let url = try #require(Bundle.module.url(forResource: "english", withExtension: "png", subdirectory: "Fixtures"))
    let result = try await Ocr.run(url)
    #expect(result.pages.first?.paragraphs.isEmpty == false)
}

private func fixture() -> Scan {
    Scan(
        file: "OL1M.pdf",
        pages: [
            Page(
                index: 1,
                width: 100,
                height: 200,
                lines: [
                    Line(
                        text: "Title",
                        confidence: 1,
                        bounds: Bounds(CGRect(x: 0.1, y: 0.8, width: 0.5, height: 0.1))
                    ),
                    Line(
                        text: "Body",
                        confidence: 0.9,
                        bounds: Bounds(CGRect(x: 0.1, y: 0.6, width: 0.5, height: 0.1))
                    )
                ],
                title: "Title",
                paragraphs: ["Body"],
                lists: [["first"]],
                tables: [[["A", "B"], ["1", "2"]]]
            )
        ]
    )
}
