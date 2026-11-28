import Foundation

/// A byte lexer: each language marks ranges of `kinds`; everything else stays
/// plain. Bytes above ASCII count as letters, so ranges never split a code
/// point. The rules mirror the Compose lexer (`aiux/elements/code`).
struct AIELexer {
    let bytes: [UInt8]
    var kinds: [AIEToken.Kind]
    /// Exclusive end of the region being lexed (narrowed for embedded script and style).
    var end: Int

    init(bytes: [UInt8]) {
        self.bytes = bytes
        kinds = Array(repeating: .plain, count: bytes.count)
        end = bytes.count
    }

    mutating func run(language: String) {
        switch language {
        case "bash": bash()
        case "css": css(from: 0)
        case "diff": diff()
        case "html": html()
        case "json": json()
        case "markdown": markdown()
        case "yaml": yaml()
        default:
            if let grammar = AIEGrammar.all[language] { code(grammar, from: 0) }
        }
    }

    func lines() -> [[AIEToken]] {
        var result: [[AIEToken]] = []
        var line: [AIEToken] = []
        var start = 0
        let count = bytes.count
        for i in 0...count {
            let newline = i < count && bytes[i] == 10
            // Never split inside a code point (an escape can end mid-character).
            let changes = i < count && i > start && kinds[i] != kinds[start] && bytes[i] & 0xC0 != 0x80
            guard i == count || newline || changes else { continue }
            if i > start {
                line.append(AIEToken(String(decoding: bytes[start..<i], as: UTF8.self), kinds[start]))
            }
            start = newline ? i + 1 : i
            if newline {
                result.append(line)
                line = []
            }
        }
        result.append(line)
        return result
    }

    // MARK: - Scanning helpers

    /// The byte at `i`, or 0 outside the region.
    func at(_ i: Int) -> UInt8 { i >= 0 && i < end ? bytes[i] : 0 }

    func has(_ literal: String, at i: Int, ignoringCase: Bool = false) -> Bool {
        var j = i
        for expected in literal.utf8 {
            var actual = at(j)
            if ignoringCase, actual >= 65, actual <= 90 { actual += 32 }
            if actual != expected { return false }
            j += 1
        }
        return true
    }

    mutating func mark(_ kind: AIEToken.Kind, _ from: Int, _ to: Int) {
        var i = from
        let limit = min(to, end)
        while i < limit {
            kinds[i] = kind
            i += 1
        }
    }

    func word(_ from: Int, _ to: Int) -> String {
        String(decoding: bytes[from..<max(from, min(to, end))], as: UTF8.self)
    }

    /// Index after the closing quote, or where the unterminated string stops.
    func quotedEnd(_ open: Int, multiline: Bool = false, escapes: Bool = true) -> Int {
        let quote = bytes[open]
        var i = open + 1
        while i < end {
            let c = bytes[i]
            if escapes, c == ascii("\\") {
                i += 2
            } else if c == quote {
                return i + 1
            } else if c == 10, !multiline {
                return i
            } else {
                i += 1
            }
        }
        return end
    }

    /// Index after the next `closer` at or after `from`, or the end.
    func after(_ closer: String, from: Int) -> Int {
        var j = from
        while j < end {
            if has(closer, at: j) { return j + closer.utf8.count }
            j += 1
        }
        return end
    }

    func lineEnd(_ from: Int) -> Int {
        var j = from
        while j < end, bytes[j] != 10 { j += 1 }
        return j
    }

    func skipBlanks(_ from: Int, _ limit: Int) -> Int {
        var i = from
        while i < limit, isBlank(at(i)) { i += 1 }
        return i
    }

    func skipSpaces(_ from: Int) -> Int {
        var i = from
        while i < end, isSpace(bytes[i]) { i += 1 }
        return i
    }
}

func ascii(_ scalar: Unicode.Scalar) -> UInt8 { UInt8(ascii: scalar) }

func isDigit(_ c: UInt8) -> Bool { c >= 48 && c <= 57 }
func isUpper(_ c: UInt8) -> Bool { c >= 65 && c <= 90 }
func isLower(_ c: UInt8) -> Bool { c >= 97 && c <= 122 }
func isASCIIAlnum(_ c: UInt8) -> Bool { isDigit(c) || isUpper(c) || isLower(c) }
func isLetter(_ c: UInt8) -> Bool { isUpper(c) || isLower(c) || c >= 128 }
func isBlank(_ c: UInt8) -> Bool { c == 32 || c == 9 }
func isSpace(_ c: UInt8) -> Bool { c == 32 || (c >= 9 && c <= 13) }

func isOneOf(_ c: UInt8, _ set: String) -> Bool { set.utf8.contains(c) }

/// Cached forward search. Callers ask with non-decreasing positions, which
/// keeps repeated failed searches (many unmatched openers) linear.
struct AIEFinder {
    private let pattern: [UInt8]
    private var cached: Int?

    init(_ pattern: String) {
        self.pattern = Array(pattern.utf8)
    }

    /// Index of the next match at or after `from` ending at or before `limit`.
    mutating func next(in bytes: [UInt8], from: Int, limit: Int) -> Int? {
        if cached == nil || cached! < from {
            var j = from
            let last = bytes.count - pattern.count
            while j <= last, !bytes[j..<(j + pattern.count)].elementsEqual(pattern) { j += 1 }
            cached = j <= last ? j : Int.max
        }
        guard let found = cached, found != Int.max, found + pattern.count <= limit else { return nil }
        return found
    }
}
