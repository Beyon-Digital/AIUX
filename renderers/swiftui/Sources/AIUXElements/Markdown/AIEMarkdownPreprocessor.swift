import Foundation

/// Source rewrites applied before `AttributedString` parsing: the streaming
/// repair, then task list markers become private-use sentinels (Foundation has
/// no task lists).
enum AIEMarkdownPreprocessor {
    static let uncheckedSentinel: Character = "\u{E000}"
    static let checkedSentinel: Character = "\u{E001}"

    struct Fence {
        let marker: Character
        let length: Int
        let quoted: Bool
    }

    static func process(_ source: String, streaming: Bool) -> String {
        let text = streaming ? aieCloseMarkdown(source) : source.replacingOccurrences(of: "\r\n", with: "\n")
        var fence: Fence?
        return text.split(separator: "\n", omittingEmptySubsequences: false)
            .map { line -> String in
                let wasOpen = fence != nil
                fence = advance(fence, over: line)
                return wasOpen || fence != nil ? String(line) : replacingTaskMarker(String(line))
            }
            .joined(separator: "\n")
    }

    // MARK: - Fences

    /// The line without indentation and quote markers.
    static func afterQuote(_ line: Substring) -> Substring {
        line.drop { $0 == " " || $0 == "\t" || $0 == ">" }
    }

    /// Length of a leading list marker and the spaces after it, or 0.
    static func listMarkerLength(_ text: Substring) -> Int {
        guard let first = text.first else { return 0 }
        var length = 1
        if !"-*+".contains(first) {
            let digits = text.prefix { $0.isASCII && $0.isNumber }.count
            guard digits >= 1, digits <= 9, let end = text.dropFirst(digits).first,
                  end == "." || end == ")" else { return 0 }
            length = digits + 1
        }
        let spaces = text.dropFirst(length).prefix { $0 == " " || $0 == "\t" }.count
        return spaces > 0 ? length + spaces : 0
    }

    /// The fence state after `line`, given the state before it.
    static func advance(_ fence: Fence?, over line: Substring) -> Fence? {
        let quoted = line.first { !$0.isWhitespace } == ">"
        var open = fence
        // A quoted fence ends with its quote.
        if let current = open, current.quoted, !quoted { open = nil }
        var body = afterQuote(line)
        if let current = open {
            let length = body.prefix { $0 == current.marker }.count
            let closes = length >= current.length && body.dropFirst(length).allSatisfy(\.isWhitespace)
            return closes ? nil : current
        }
        body = body.dropFirst(listMarkerLength(body))
        guard let marker = body.first, marker == "`" || marker == "~" else { return nil }
        let length = body.prefix { $0 == marker }.count
        guard length >= 3, marker == "~" || !body.dropFirst(length).contains("`") else { return nil }
        return Fence(marker: marker, length: length, quoted: quoted)
    }

    // MARK: - Task lists

    private static func replacingTaskMarker(_ line: String) -> String {
        let body = afterQuote(line[...])
        let length = listMarkerLength(body)
        guard length > 0 else { return line }
        let rest = body.dropFirst(length)
        let marker = Array(rest.prefix(4))
        guard marker.count >= 3, marker[0] == "[", marker[2] == "]", " xX".contains(marker[1]),
              marker.count == 3 || marker[3] == " " else { return line }
        let sentinel = marker[1] == " " ? uncheckedSentinel : checkedSentinel
        let after = rest.dropFirst(3).drop { $0 == " " }
        // The sentinel also keeps an empty item, which Foundation would drop.
        return String(line[line.startIndex..<rest.startIndex]) + String(sentinel) + String(after)
    }
}
