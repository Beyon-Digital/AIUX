import XCTest
@testable import AIUXElements

final class AIEHighlightTests: XCTestCase {
    private let languages = [
        "bash", "css", "diff", "html", "javascript", "json", "jsx", "markdown", "python", "sql", "tsx",
        "typescript", "yaml", "kotlin", "swift", "rust",
    ]

    /// The text of every token of `kind`.
    private func texts(_ code: String, _ language: String, _ kind: AIEToken.Kind) -> [String] {
        aieHighlight(code, language: language).flatMap { $0 }.filter { $0.kind == kind }.map(\.text)
    }

    private func joined(_ lines: [[AIEToken]]) -> String {
        lines.map { $0.map(\.text).joined() }.joined(separator: "\n")
    }

    func testLinesAndPlainFallback() {
        XCTAssertEqual(aieHighlight("", language: "swift"), [[]])
        XCTAssertEqual(aieHighlight("a\r\n\nb", language: nil), [[AIEToken("a")], [], [AIEToken("b")]])
        XCTAssertEqual(aieHighlight("let x", language: "brainfuck"), [[AIEToken("let x")]])
    }

    func testAliases() {
        for (alias, name) in [("ts", "typescript"), ("js", "javascript"), ("sh", "bash"), ("yml", "yaml"),
                              ("kt", "kotlin"), ("py", "python"), ("rs", "rust"), ("TS", "typescript")] {
            let code = "if x # y // z \"s\" 1"
            XCTAssertEqual(aieHighlight(code, language: alias), aieHighlight(code, language: name), alias)
        }
    }

    func testProgrammingLanguages() {
        let ts = "const n: number = add(1.5, 'a') // done"
        XCTAssertEqual(texts(ts, "ts", .keyword), ["const"])
        XCTAssertEqual(texts(ts, "ts", .type), ["number"])
        XCTAssertEqual(texts(ts, "ts", .function), ["add"])
        XCTAssertEqual(texts(ts, "ts", .number), ["1.5"])
        XCTAssertEqual(texts(ts, "ts", .string), ["'a'"])
        XCTAssertEqual(texts(ts, "ts", .comment), ["// done"])

        XCTAssertEqual(texts("x = a / b / c", "js", .string), [])
        XCTAssertEqual(texts("x = /a[/]b/g", "js", .string), ["/a[/]b/g"])
        XCTAssertEqual(texts("<p className=\"a\">Don't wait for {name}</p>", "jsx", .string), ["\"a\""])
        XCTAssertEqual(texts("<p>for the <Card /></p>", "tsx", .keyword), ["p", "p"])
        XCTAssertEqual(texts("<p>for the <Card /></p>", "tsx", .type), ["Card"])

        XCTAssertEqual(texts("def run(x):\n    return f\"\"\"a\nb\"\"\"  # c", "py", .string), ["f\"\"\"a", "b\"\"\""])
        XCTAssertEqual(texts("def run(x): pass", "py", .function), ["run"])
        XCTAssertEqual(texts("SELECT count(*) FROM t -- x", "sql", .keyword), ["SELECT", "FROM"])
        XCTAssertEqual(texts("/* a /* b */ c */ val x", "kt", .comment), ["/* a /* b */ c */"])
        XCTAssertEqual(texts("let s = #\"a \"b\" c\"#", "swift", .string), ["#\"a \"b\" c\"#"])
        XCTAssertEqual(texts("fn f<'a>(c: char) { println!('x') }", "rs", .string), ["'x'"])
        XCTAssertEqual(texts("fn f<'a>(c: char) { println!(\"\") }", "rs", .function), ["f", "println!"])
        XCTAssertEqual(texts("fn f<'a>(c: char) {}", "rs", .type), ["'a", "char"])
    }

    func testDataAndMarkupLanguages() {
        XCTAssertEqual(texts("{\"a\": \"b\", \"n\": -2e3, \"t\": true}", "json", .function), ["\"a\"", "\"n\"", "\"t\""])
        XCTAssertEqual(texts("{\"a\": \"b\", \"n\": -2e3}", "json", .number), ["-2e3"])

        let shell = "export A=1\nif true; then echo \"$HOME\" # hi\nfi"
        XCTAssertEqual(texts(shell, "sh", .keyword), ["export", "if", "then", "fi"])
        XCTAssertEqual(texts(shell, "sh", .function), ["true", "echo"])
        XCTAssertEqual(texts(shell, "sh", .comment), ["# hi"])
        XCTAssertEqual(texts("cat <<EOF\nif x\nEOF\nls", "bash", .string), ["<<EOF".dropFirst(2).description, "if x", "EOF"])

        let yaml = "name: app\ncount: 3\non: true\ntext: |\n  a: b\nnext: 'q'"
        XCTAssertEqual(texts(yaml, "yaml", .number), ["3"])
        XCTAssertEqual(texts(yaml, "yaml", .string), ["  a: b", "'q'"])
        XCTAssertEqual(texts(yaml, "yaml", .function), ["name", "count", "on", "text", "next"])

        let diff = "--- a\n+++ b\n@@ -1 +1 @@\n-old\n+new"
        XCTAssertEqual(texts(diff, "diff", .comment), ["--- a", "+++ b"])
        XCTAssertEqual(texts(diff, "diff", .keyword), ["-old"])
        XCTAssertEqual(texts(diff, "diff", .string), ["+new"])

        let html = "<!-- c --><a href=\"u\">x &amp; y</a><script>let a</script>"
        XCTAssertEqual(texts(html, "html", .keyword), ["a", "a", "script", "let", "script"])
        XCTAssertEqual(texts(html, "html", .function), ["href"])
        XCTAssertEqual(texts(html, "html", .number), ["&amp;"])

        let css = "@media print { .a:hover { color: #fff; width: 10px } }"
        XCTAssertEqual(texts(css, "css", .keyword), ["@media", "color", "width"])
        XCTAssertEqual(texts(css, "css", .number), ["#fff", "10px"])

        XCTAssertEqual(texts("# T\n- a `b` [c](d)", "markdown", .keyword), ["# T"])
        XCTAssertEqual(texts("# T\n- a `b` [c](d)", "markdown", .string), ["`b`", "(d)"])
    }

    func testAnsi() {
        let lines = aieHighlight("\u{1B}[1;31merror\u{1B}[0m ok\n\u{1B}[90mdim\u{1B}[38;5;2mg\u{1B}[39m.", language: "ansi")
        XCTAssertEqual(lines, [
            [AIEToken("error", ansi: .red, bold: true), AIEToken(" ok")],
            [AIEToken("dim", ansi: .gray), AIEToken("g", ansi: .green), AIEToken(".")],
        ])
        XCTAssertEqual(joined(aieHighlight("10%\r100%\r\ndone\u{1B}]0;title\u{7}\u{1B}[2K!", language: "ansi")), "100%\ndone!")
        XCTAssertEqual(joined(aieHighlight("a\u{1B}[31", language: "ansi")), "a")
        XCTAssertEqual(joined(aieHighlight("a\u{1B}", language: "ansi")), "a")
    }

    /// Every language keeps the text intact and survives unterminated input.
    func testUnterminatedInputIsPreserved() {
        let samples = [
            "\"abc", "'abc", "`abc ${x", "/* abc", "<!-- abc", "<a href=\"", "\"\"\"x", "'''x", "r###\"x",
            "#\"x", "\\", "\"\\", "'\\", "/[", "<div>{a", "</", "<", "&amp", "cat <<E\nx", "${", "$",
            "a: \"x\ny", "k: |", "```\nx", "[a](b", "**x", "@", "#", "1e+", "0x", "héllo \"wörld 🎉",
            "'é", "fn f<'", "{\"a\":",
        ]
        for language in languages {
            for sample in samples {
                for code in [sample, sample + "\n", "x = " + sample + "\ny"] {
                    XCTAssertEqual(joined(aieHighlight(code, language: language)), code, "\(language): \(code)")
                }
            }
        }
    }

    func testRandomInputIsPreserved() {
        let alphabet = Array("abAB019 _$@#\"'`\\/*<>=!?:;.,(){}[]-+|&%~^\n\té🎉")
        var generator = SeededGenerator(state: 7)
        for _ in 0..<400 {
            let code = String((0..<60).map { _ in alphabet.randomElement(using: &generator)! })
            for language in languages {
                XCTAssertEqual(joined(aieHighlight(code, language: language)), code, "\(language): \(code)")
            }
            _ = aieHighlight("\u{1B}[" + code, language: "ansi")
        }
    }

    /// Repeated unmatched openers would take minutes if any scan were quadratic.
    func testLargeAdversarialInputIsFast() {
        let units = ["(/", "\"", "'", "`", "[", "**", "${", "<a ", "/*", "r#", "#", "<", "&", "{", "a: ", "<<A\n"]
        let start = Date()
        for language in languages + ["ansi"] {
            for unit in units {
                _ = aieHighlight(String(repeating: unit, count: 40_000 / unit.utf8.count), language: language)
            }
        }
        XCTAssertLessThan(Date().timeIntervalSince(start), 30)
    }

    /// Shared cases, when `design/fixtures/highlight` exists.
    func testSharedFixtures() throws {
        var root = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { root.deleteLastPathComponent() }
        let directory = root.appendingPathComponent("design/fixtures/highlight", isDirectory: true)
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil))?
            .filter { $0.pathExtension == "json" } ?? []
        guard !files.isEmpty else { throw XCTSkip("No fixtures in \(directory.path)") }

        for file in files {
            let cases = try JSONDecoder().decode([FixtureCase].self, from: Data(contentsOf: file))
            XCTAssertFalse(cases.isEmpty, file.lastPathComponent)
            for testCase in cases {
                let lines = aieHighlight(testCase.code, language: testCase.language)
                let expected = testCase.tokens.map { line in
                    line.map {
                        AIEToken($0.text, $0.kind, ansi: $0.ansi, bold: $0.bold ?? false)
                    }
                }
                XCTAssertEqual(lines.count, expected.count, "\(file.lastPathComponent): \(testCase.name)")
                for (index, (line, wanted)) in zip(lines, expected).enumerated() {
                    XCTAssertEqual(line, wanted, "\(file.lastPathComponent): \(testCase.name), line \(index)")
                }
            }
        }
    }

    private struct FixtureCase: Decodable {
        struct Token: Decodable {
            var text: String
            var kind: AIEToken.Kind
            var ansi: AIEAnsiColor?
            var bold: Bool?
        }
        var name: String
        var language: String?
        var code: String
        var tokens: [[Token]]
    }

    private struct SeededGenerator: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
    }
}
