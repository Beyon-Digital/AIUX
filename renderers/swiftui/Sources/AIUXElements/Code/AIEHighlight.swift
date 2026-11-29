import Foundation

/// SGR foreground colours from `ansi` input. Bright variants collapse into the
/// normal ones, except bright black (`gray`).
public enum AIEAnsiColor: String, Codable, CaseIterable, Hashable, Sendable {
    case black, red, green, yellow, blue, magenta, cyan, white, gray
}

/// A run of text with one style within a line.
public struct AIEToken: Hashable, Sendable {
    public enum Kind: String, Codable, CaseIterable, Hashable, Sendable {
        case keyword, string, comment, number, function, type, plain
    }

    public var text: String
    public var kind: Kind
    /// `ansi` and `bold` are only set for `ansi` input.
    public var ansi: AIEAnsiColor?
    public var bold: Bool

    public init(_ text: String, _ kind: Kind = .plain, ansi: AIEAnsiColor? = nil, bold: Bool = false) {
        self.text = text
        self.kind = kind
        self.ansi = ansi
        self.bold = bold
    }
}

/// Splits `code` into lines of tokens. Linear in the input size. Unknown or
/// missing languages come back as plain text; unterminated constructs run to
/// the end of their line or of the input.
public func aieHighlight(_ code: String, language: String?) -> [[AIEToken]] {
    let name = AIELanguage.normalize(language)
    if name == "ansi" { return aieParseAnsi(code) }

    var bytes: [UInt8] = []
    bytes.reserveCapacity(code.utf8.count)
    for byte in code.utf8 {
        if byte == 10, bytes.last == 13 { bytes.removeLast() }
        bytes.append(byte)
    }
    var lexer = AIELexer(bytes: bytes)
    lexer.run(language: name)
    return lexer.lines()
}

enum AIELanguage {
    private static let aliases = [
        "ts": "typescript", "js": "javascript", "sh": "bash", "yml": "yaml",
        "kt": "kotlin", "py": "python", "rs": "rust",
    ]

    static func normalize(_ language: String?) -> String {
        let raw = (language ?? "").trimmingCharacters(in: .whitespaces).lowercased()
        return aliases[raw] ?? raw
    }
}

/// Highlighting results, shared so scrolling does not lex the same code again.
final class AIEHighlightCache: @unchecked Sendable {
    static let shared = AIEHighlightCache()

    private final class Key: NSObject {
        let code: String
        let language: String
        init(_ code: String, _ language: String) {
            self.code = code
            self.language = language
        }
        override var hash: Int {
            var hasher = Hasher()
            hasher.combine(code)
            hasher.combine(language)
            return hasher.finalize()
        }
        override func isEqual(_ object: Any?) -> Bool {
            guard let other = object as? Key else { return false }
            return other.language == language && other.code == code
        }
    }

    private final class Value {
        let lines: [[AIEToken]]
        init(_ lines: [[AIEToken]]) { self.lines = lines }
    }

    private let cache: NSCache<Key, Value> = {
        let cache = NSCache<Key, Value>()
        cache.totalCostLimit = 4_000_000
        return cache
    }()

    func lines(_ code: String, language: String?) -> [[AIEToken]] {
        let key = Key(code, language ?? "")
        if let hit = cache.object(forKey: key) { return hit.lines }
        let lines = aieHighlight(code, language: language)
        cache.setObject(Value(lines), forKey: key, cost: code.utf8.count)
        return lines
    }
}
