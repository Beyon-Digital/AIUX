import SwiftUI
import XCTest
@testable import AIUXElements

final class AIEMarkdownTests: XCTestCase {
    private func parse(_ source: String, streaming: Bool = false) -> [AIEMarkdownBlock.Kind] {
        AIEMarkdownParser.parse(source, streaming: streaming).map(\.kind)
    }

    private func plain(_ text: AttributedString) -> String { String(text.characters) }

    /// Every visible string in the blocks, in order.
    private func visible(_ blocks: [AIEMarkdownBlock]) -> [String] {
        blocks.flatMap { block -> [String] in
            switch block.kind {
            case .paragraph(let text), .heading(_, let text): [plain(text)]
            case .code(_, let code): [code]
            case .quote(let inner): visible(inner)
            case .list(_, let items): items.flatMap { visible($0.blocks) }
            case .table(let table): (table.header + table.rows.flatMap { $0 }).map(plain)
            case .rule: []
            }
        }
    }

    /// `design/fixtures/markdown`, shared with the other renderers.
    private func fixtures<Case: Decodable>(_ name: String) throws -> [Case] {
        var root = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { root.deleteLastPathComponent() }
        let file = root.appendingPathComponent("design/fixtures/markdown/\(name)")
        guard FileManager.default.fileExists(atPath: file.path) else { throw XCTSkip("No \(file.path)") }
        return try JSONDecoder().decode([Case].self, from: Data(contentsOf: file))
    }

    // MARK: - Blocks

    func testBlocks() {
        let blocks = parse("## Title\n\nBody\n\n> quoted\n\n---\n\n```swift\nlet x = 1\n\n```")
        XCTAssertEqual(blocks.count, 5)
        guard case .heading(2, let title) = blocks[0], case .paragraph(let body) = blocks[1],
              case .quote(let quote) = blocks[2], case .rule = blocks[3],
              case .code("swift", let code) = blocks[4] else { return XCTFail("\(blocks)") }
        XCTAssertEqual(plain(title), "Title")
        XCTAssertEqual(plain(body), "Body")
        XCTAssertEqual(visible(quote), ["quoted"])
        XCTAssertEqual(code, "let x = 1\n")
    }

    func testBlockIDsAreUniqueAcrossChunks() {
        let ids = AIEMarkdownParser.parse("One\n\nTwo\n\n## Three\n\nFour", streaming: false).map(\.id)
        XCTAssertEqual(ids, [0, 1, 2, 3])
    }

    func testSplittingKeepsListsFencesAndReferencesTogether() {
        XCTAssertEqual(AIEMarkdownParser.split("- a\n\n  more\n\n- b").count, 1)
        XCTAssertEqual(AIEMarkdownParser.split("```\na\n\nb\n```").count, 1)
        XCTAssertEqual(AIEMarkdownParser.split("[x][r]\n\nText\n\n[r]: https://a.com").count, 1)
        XCTAssertEqual(AIEMarkdownParser.split("A\n\nB").count, 2)
    }

    func testOnlyRealReferenceDefinitionsStopSplitting() {
        for source in [
            "Use a[i]: it works\n\nB",
            "```swift\nlet a = [Int]: x\n[r]: not-a-link\n```\n\nB",
            "~~~\n[r]: x\n~~~\n\nB",
            "    [r]: indented code\n\nB",
            "[a] and [b]: done\n\nB",
        ] {
            XCTAssertEqual(AIEMarkdownParser.split(source).count, 2, source)
        }
        for definition in ["[r]: https://a.com", "   [r]: https://a.com", "> [r]: /a", "- [r]: /a"] {
            XCTAssertEqual(AIEMarkdownParser.split("[x][r]\n\nText\n\n\(definition)").count, 1, definition)
        }
        XCTAssertEqual(AIEMarkdownParser.split("> ```\n> a\n[r]: https://a.com\n\nB").count, 1)
    }

    func testImagesBecomeLinksToTheirAltText() {
        func runs(_ source: String) -> [(String, String?)] {
            guard case .paragraph(let text)? = parse(source).first else { return [] }
            XCTAssertTrue(text.runs.allSatisfy { $0.imageURL == nil }, source)
            return text.runs.map { (String(text[$0.range].characters), $0.link?.absoluteString) }
        }
        let url = "https://x.test/a.png"
        XCTAssertEqual(runs("![chart](\(url))").map(\.0), ["chart"])
        XCTAssertEqual(runs("![chart](\(url))").map(\.1), [url])
        XCTAssertEqual(runs("![](\(url))").map(\.0), ["Image"])
        XCTAssertEqual(runs("![](\(url))").map(\.1), [url])
        XCTAssertEqual(runs("[![b](\(url))](https://x.test/page)").map(\.1), ["https://x.test/page"])
        XCTAssertEqual(runs("![local](a.png)").map(\.1), [nil])
    }

    func testListsAndTasks() {
        let blocks = parse("3. three\n4. four\n\ntext\n\n- [ ] todo\n- [x] done\n  - nested\n- [ ]\n- plain [x]")
        guard case .list(true, let ordered) = blocks.first, case .list(false, let items) = blocks.last else {
            return XCTFail("\(blocks)")
        }
        XCTAssertEqual(ordered.map(\.ordinal), [3, 4])
        XCTAssertEqual(items.map(\.checked), [false, true, false, nil])
        XCTAssertEqual(visible(items[0].blocks), ["todo"])
        XCTAssertEqual(visible(items[1].blocks), ["done", "nested"])
        XCTAssertEqual(visible(items[3].blocks), ["plain [x]"])
    }

    func testTaskMarkersInsideCodeAreUntouched() {
        XCTAssertEqual(visible(AIEMarkdownParser.parse("```\n- [x] a\n```", streaming: false)), ["- [x] a"])
    }

    func testTaskSentinelsNeverShow() {
        for source in ["    - [x] a", "text\n2. [ ] b"] {
            let shown = visible(AIEMarkdownParser.parse(source, streaming: false)).joined()
            XCTAssertTrue(shown.contains("[x] a") || shown.contains("[ ] b"), shown)
        }
    }

    func testTableKeepsEmptyCells() {
        let blocks = parse("| a | b | c |\n|:--|:-:|--:|\n| 1 |  | **3** |")
        guard case .table(let table) = blocks.first else { return XCTFail("\(blocks)") }
        XCTAssertEqual(table.alignments, [.leading, .center, .trailing])
        XCTAssertEqual(table.header.map(plain), ["a", "b", "c"])
        XCTAssertEqual(table.rows.map { $0.map(plain) }, [["1", "", "3"]])
    }

    // MARK: - Links

    func testOnlySafeSchemesStayTappable() {
        let source = "[a](https://a.com) [b](http://b.com) [c](mailto:a@b.com) [d](aiux-cite:s1) "
            + "[e](javascript:alert(1)) [f](file:///etc/passwd) [g](data:text/html,x) [h](/relative) [i](https:nohost)"
        guard case .paragraph(let text) = parse(source).first else { return XCTFail() }
        XCTAssertEqual(text.runs.compactMap { $0.link?.scheme }, ["https", "http", "mailto", "aiux-cite"])
        XCTAssertEqual(plain(text), "a b c d e f g h i")
    }

    func testCitationUnits() {
        guard case .paragraph(let text) = parse("See this [1](aiux-cite:s%201). Done").first else { return XCTFail() }
        let units = aieMarkdownUnits(text).map { unit in
            unit.map { piece in
                switch piece {
                case .text(let word): plain(word)
                case .citation(let id): "<\(id)>"
                }
            }.joined()
        }
        XCTAssertEqual(units, ["See", "this", "<s 1>.", "Done"])
    }

    func testCitationWithoutASourceKeepsItsText() {
        guard case .paragraph(let text) = parse("[a](aiux-cite:s1) [late](aiux-cite:s2)").first else {
            return XCTFail()
        }
        let units = aieMarkdownUnits(aieMarkdownPlainCitations(text, known: ["s1"])).map { unit in
            unit.map { piece in
                switch piece {
                case .text(let word): plain(word)
                case .citation(let id): "<\(id)>"
                }
            }.joined()
        }
        XCTAssertEqual(units, ["<s1>", "late"])
    }

    // MARK: - Streaming

    func testSharedStreamingFixtures() throws {
        struct Case: Decodable { var input: String; var closed: String }
        let cases: [Case] = try fixtures("streaming.json")
        for item in cases {
            XCTAssertEqual(aieCloseMarkdown(item.input), item.closed, item.input.debugDescription)
        }
    }

    func testSharedLinkFixtures() throws {
        struct Case: Decodable { var url: String; var tappable: Bool }
        let cases: [Case] = try fixtures("links.json")
        for item in cases {
            let allowed = URL(string: item.url).map(aieIsSafeMarkdownLink) ?? false
            XCTAssertEqual(allowed, item.tappable, item.url.debugDescription)
        }
    }

    func testHidesHalfTypedBlockMarkers() {
        for tail in ["#", "##", "-", "*", "1.", "- [", "- [x", ">", "`", "``", "```", "```swift", "="] {
            XCTAssertEqual(
                visible(AIEMarkdownParser.parse("Text\n\(tail)", streaming: true)).joined(), "Text", tail)
        }
    }

    func testOpenFence() {
        guard case .code("py", "a = 1") = parse("```py\na = 1", streaming: true).first else { return XCTFail() }
        guard case .code(_, "a") = parse("```\na\n``", streaming: true).first else { return XCTFail() }
        guard case .quote(let inner) = parse("> ```\n> a", streaming: true).first,
              case .code(_, "a") = inner.first?.kind else { return XCTFail() }
    }

    func testStreamingTable() {
        for prefix in ["| Name | Age", "| Name | Age |", "| Name | Age |\n|", "| Name | Age |\n|:--|--"] {
            guard case .table(let table) = parse(prefix, streaming: true).first else {
                XCTFail(prefix)
                continue
            }
            XCTAssertEqual(table.header.map(plain), ["Name", "Age"], prefix)
        }
        XCTAssertTrue(parse("|", streaming: true).isEmpty)
        guard case .table(let table) = parse("| a |\n|---|\n| **bo", streaming: true).first else { return XCTFail() }
        XCTAssertEqual(table.rows.map { $0.map(plain) }, [["bo"]])
    }

    /// No prefix of a document may show raw markers.
    func testNoRawMarkersAtAnyPrefix() {
        let source = """
        ## Fix the **cache** key

        The `locale` field is _ignored_, see [the docs](https://example.com/a_b) and ~~old~~ notes.[1](aiux-cite:s1)

        - [x] Reproduce
        - [ ] Add a **test**
          1. nested *item*

        > Quoted `text`

        | Field | Used |
        |-------|:----:|
        | `id`  | **yes** |

        ```swift
        let key = user.id
        ```

        Done.
        """
        let markers = ["*", "_", "~", "`", "#", "[", "]", "|", "](", "\u{E000}", "\u{E001}"]
        for length in 1...source.count {
            let prefix = String(source.prefix(length))
            let blocks = AIEMarkdownParser.parse(prefix, streaming: true)
            let shown = visible(blocks).joined(separator: " ")
                .replacingOccurrences(of: "let key = user.id", with: "")
            for marker in markers {
                XCTAssertFalse(shown.contains(marker), "\(marker) in \(shown.debugDescription) from \(prefix.suffix(30).debugDescription)")
            }
        }
    }

    func testCompleteTextIsUnchangedByStreamingRepair() {
        for source in ["a **b** c", "`x` [y](https://z.com)", "| a |\n|---|\n| 1 |", "```\nx\n```", "a\n\n---"] {
            XCTAssertEqual(parse(source, streaming: true), parse(source), source)
        }
    }

    func testOddInputDoesNotCrash() {
        let samples = ["", "\n\n", "|", "||", "|\n|", "```", "> ", "- ", "[", "]", "![", "**", "\\", "<div>", "[a]:", "\u{E000}"]
        for sample in samples {
            for streaming in [false, true] {
                _ = parse(sample, streaming: streaming)
                _ = parse("text\n" + sample, streaming: streaming)
            }
        }
        _ = parse(String(repeating: "[*_`~", count: 2000), streaming: true)
    }

    // MARK: - Rendering

    @MainActor
    func testViewsRender() {
        let source = "# T\n\nA **b** `c` [1](aiux-cite:s)\n\n- [x] d\n\n> e\n\n| f | g |\n|---|---|\n| 1 | 2 |\n\n```swift\nlet x\n```\n\n---"
        let views: [AnyView] = [
            AnyView(AIEMarkdown(source)),
            AnyView(AIEMarkdown(source, streaming: true, citation: { AnyView(Text($0)) })),
            AnyView(AIECodeBlock(code: "a\nb\n", language: "swift", title: "A.swift", lineNumbers: true,
                                 addedLines: [1], removedLines: [2], maxHeight: 100) { Text("x") }),
            AnyView(AIECodeBlock(code: String(repeating: "wide ", count: 100), highlightedLines: [1])),
            AnyView(AIECodeBlock(code: "\u{1B}[31mred", language: "ansi", wrap: true, size: .sm, destructive: true)),
        ]
        for view in views {
            let renderer = ImageRenderer(content: view.frame(width: 360))
            let image = renderer.cgImage
            XCTAssertNotNil(image)
            XCTAssertGreaterThan(image?.height ?? 0, 10)
        }
    }
}
