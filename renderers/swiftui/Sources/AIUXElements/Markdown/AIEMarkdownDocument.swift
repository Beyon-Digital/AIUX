import SwiftUI

struct AIEMarkdownBlock: Identifiable, Equatable, Sendable {
    indirect enum Kind: Equatable, Sendable {
        case paragraph(AttributedString)
        case heading(level: Int, text: AttributedString)
        case code(language: String?, code: String)
        case quote([AIEMarkdownBlock])
        case list(ordered: Bool, items: [AIEMarkdownListItem])
        case table(AIEMarkdownTable)
        case rule
    }

    /// Position among its siblings; stable while text is appended.
    var id: Int
    var kind: Kind
}

struct AIEMarkdownListItem: Identifiable, Equatable, Sendable {
    var id: Int
    var ordinal: Int
    /// nil for an ordinary item, otherwise the checkbox state.
    var checked: Bool?
    var blocks: [AIEMarkdownBlock]
}

struct AIEMarkdownTable: Equatable, Sendable {
    enum Alignment: Equatable, Sendable { case leading, center, trailing }

    var alignments: [Alignment]
    var header: [AttributedString]
    var rows: [[AttributedString]]
}

/// Links an element may act on. Everything else renders as plain text.
func aieIsSafeMarkdownLink(_ url: URL) -> Bool {
    switch url.scheme?.lowercased() {
    case "http", "https": return !(url.host() ?? "").isEmpty
    case "mailto": return url.absoluteString.count > "mailto:".count
    case "aiux-cite": return aieCitationID(url) != nil
    default: return false
    }
}

/// The id in an `aiux-cite:<id>` link.
func aieCitationID(_ url: URL) -> String? {
    guard url.scheme?.lowercased() == "aiux-cite" else { return nil }
    let raw = String(url.absoluteString.dropFirst("aiux-cite:".count))
    let id = raw.removingPercentEncoding ?? raw
    return id.isEmpty ? nil : id
}

enum AIEMarkdownParser {
    /// Parses `source`, reusing cached results for every unchanged chunk so
    /// that streaming only re-parses the block that is growing.
    static func parse(_ source: String, streaming: Bool) -> [AIEMarkdownBlock] {
        AIEMarkdownCache.shared.blocks(source, streaming: streaming, chunk: false) {
            let chunks = split(source)
            var result: [AIEMarkdownBlock] = []
            for (index, chunk) in chunks.enumerated() {
                let tail = streaming && index == chunks.count - 1
                let blocks = AIEMarkdownCache.shared.blocks(chunk, streaming: tail, chunk: true) {
                    parseChunk(AIEMarkdownPreprocessor.process(chunk, streaming: tail))
                }
                for var block in blocks {
                    block.id = result.count
                    result.append(block)
                }
            }
            return result
        }
    }

    /// Splits at blank lines that are certain to separate blocks: outside
    /// fences, before an unindented line that does not continue a list.
    static func split(_ source: String) -> [String] {
        let text = source.replacingOccurrences(of: "\r\n", with: "\n")
        // Reference definitions apply to the whole document.
        if text.contains("]:") { return [text] }

        var chunks: [String] = []
        var current: [Substring] = []
        var fence: AIEMarkdownPreprocessor.Fence?
        var blank = false
        for line in text.split(separator: "\n", omittingEmptySubsequences: false) {
            if fence != nil {
                fence = AIEMarkdownPreprocessor.advance(fence, over: line)
            } else if line.allSatisfy(\.isWhitespace) {
                blank = true
            } else {
                if blank, let first = line.first, first.isLetter || first == "#" || first == "|",
                   !current.isEmpty {
                    chunks.append(current.joined(separator: "\n"))
                    current = []
                }
                blank = false
                fence = AIEMarkdownPreprocessor.advance(nil, over: line)
            }
            current.append(line)
        }
        chunks.append(current.joined(separator: "\n"))
        return chunks
    }

    // MARK: - PresentationIntent tree

    private final class Node {
        let intent: PresentationIntent.IntentType?
        var children: [Node] = []
        var text = AttributedString()

        init(_ intent: PresentationIntent.IntentType?) {
            self.intent = intent
        }
    }

    private static func parseChunk(_ source: String) -> [AIEMarkdownBlock] {
        guard !source.allSatisfy(\.isWhitespace) else { return [] }
        let options = AttributedString.MarkdownParsingOptions(
            allowsExtendedAttributes: false,
            interpretedSyntax: .full,
            failurePolicy: .returnPartiallyParsedIfPossible
        )
        guard let parsed = try? AttributedString(markdown: source, options: options) else {
            return [AIEMarkdownBlock(id: 0, kind: .paragraph(AttributedString(source)))]
        }

        let root = Node(nil)
        for run in parsed.runs {
            var piece = AttributedString(parsed[run.range])
            piece.presentationIntent = nil
            piece.imageURL = nil
            if let link = run.link {
                if aieIsSafeMarkdownLink(link) {
                    piece.underlineStyle = Text.LineStyle.single
                } else {
                    piece.link = nil
                }
            }
            if run.inlinePresentationIntent?.contains(.strikethrough) == true {
                piece.strikethroughStyle = Text.LineStyle.single
            }

            var node = root
            let path = run.presentationIntent?.components.reversed() ?? []
            for component in path {
                if let last = node.children.last, last.intent?.identity == component.identity {
                    node = last
                } else {
                    let child = Node(component)
                    node.children.append(child)
                    node = child
                }
            }
            if node === root {
                // Raw HTML blocks carry no intent; show them as literal text.
                let child = Node(nil)
                child.text = piece
                root.children.append(child)
            } else {
                node.text.append(piece)
            }
        }
        return blocks(root.children)
    }

    private static func blocks(_ nodes: [Node]) -> [AIEMarkdownBlock] {
        nodes.enumerated().map { AIEMarkdownBlock(id: $0.offset, kind: kind($0.element)) }
    }

    private static func kind(_ node: Node) -> AIEMarkdownBlock.Kind {
        switch node.intent?.kind {
        case .header(let level):
            return .heading(level: level, text: node.text)
        case .codeBlock(let hint):
            var code = String(restoringTaskMarkers(node.text).characters)
            if code.hasSuffix("\n") { code.removeLast() }
            let language = hint?.split(whereSeparator: \.isWhitespace).first.map(String.init)
            return .code(language: language, code: code)
        case .blockQuote:
            return .quote(blocks(node.children))
        case .orderedList:
            return .list(ordered: true, items: items(node.children))
        case .unorderedList:
            return .list(ordered: false, items: items(node.children))
        case .table(let columns):
            return .table(table(node, columns: columns))
        case .thematicBreak:
            return .rule
        default:
            var text = node.text
            while text.characters.last?.isNewline == true {
                text.characters.removeLast()
            }
            return .paragraph(restoringTaskMarkers(text))
        }
    }

    /// Puts back a marker that did not end up starting a list item.
    private static func restoringTaskMarkers(_ text: AttributedString) -> AttributedString {
        var result = text
        for (sentinel, marker) in [(AIEMarkdownPreprocessor.uncheckedSentinel, "[ ] "),
                                   (AIEMarkdownPreprocessor.checkedSentinel, "[x] ")] {
            while let index = result.characters.firstIndex(of: sentinel) {
                let range = index..<result.characters.index(after: index)
                result.characters.replaceSubrange(range, with: marker)
            }
        }
        return result
    }

    private static func items(_ nodes: [Node]) -> [AIEMarkdownListItem] {
        nodes.enumerated().map { index, node in
            var ordinal = index + 1
            if case .listItem(let value) = node.intent?.kind { ordinal = value }
            var checked: Bool?
            if let first = node.children.first, case .paragraph = first.intent?.kind,
               let marker = first.text.characters.first,
               marker == AIEMarkdownPreprocessor.uncheckedSentinel
                || marker == AIEMarkdownPreprocessor.checkedSentinel {
                checked = marker == AIEMarkdownPreprocessor.checkedSentinel
                first.text.characters.removeFirst()
            }
            return AIEMarkdownListItem(id: index, ordinal: ordinal, checked: checked,
                                       blocks: blocks(node.children))
        }
    }

    private static func table(_ node: Node, columns: [PresentationIntent.TableColumn]) -> AIEMarkdownTable {
        let alignments: [AIEMarkdownTable.Alignment] = columns.map {
            switch $0.alignment {
            case .center: .center
            case .right: .trailing
            default: .leading
            }
        }
        // Foundation omits empty cells, so each one is placed by its index.
        func cells(_ row: Node) -> [AttributedString] {
            var result = Array(repeating: AttributedString(), count: alignments.count)
            for cell in row.children {
                if case .tableCell(let column) = cell.intent?.kind, result.indices.contains(column) {
                    result[column] = cell.text
                }
            }
            return result
        }
        var header = Array(repeating: AttributedString(), count: alignments.count)
        var rows: [[AttributedString]] = []
        for row in node.children {
            if case .tableHeaderRow = row.intent?.kind {
                header = cells(row)
            } else {
                rows.append(cells(row))
            }
        }
        return AIEMarkdownTable(alignments: alignments, header: header, rows: rows)
    }
}

/// Parsed blocks by source, so scrolling never re-parses.
final class AIEMarkdownCache: @unchecked Sendable {
    static let shared = AIEMarkdownCache()

    private final class Value {
        let blocks: [AIEMarkdownBlock]
        init(_ blocks: [AIEMarkdownBlock]) { self.blocks = blocks }
    }

    private let cache: NSCache<NSString, Value> = {
        let cache = NSCache<NSString, Value>()
        cache.totalCostLimit = 4_000_000
        return cache
    }()

    func blocks(_ source: String, streaming: Bool, chunk: Bool,
                make: () -> [AIEMarkdownBlock]) -> [AIEMarkdownBlock] {
        let key = "\(streaming ? 1 : 0)\(chunk ? 1 : 0)\u{0}\(source)" as NSString
        if let hit = cache.object(forKey: key) { return hit.blocks }
        let blocks = make()
        cache.setObject(Value(blocks), forKey: key, cost: source.utf8.count)
        return blocks
    }
}
