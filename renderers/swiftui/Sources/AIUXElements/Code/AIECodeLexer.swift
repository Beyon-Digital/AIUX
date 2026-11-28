import Foundation

// One scanner for the programming languages: javascript, jsx, typescript, tsx,
// python, sql, kotlin, swift and rust.

/// Word lists and switches for one language.
struct AIEGrammar: Sendable {
    let name: String
    let keywords: Set<String>
    var types: Set<String> = []
    var lineComment = "//"
    var blockComments = true
    var nestedComments = false
    /// A capitalised identifier is a type.
    var capitalTypes = true

    var isScript: Bool { ["javascript", "jsx", "typescript", "tsx"].contains(name) }
    var isJSX: Bool { name == "jsx" || name == "tsx" }

    private static func words(_ list: String) -> Set<String> {
        Set(list.split(whereSeparator: \.isWhitespace).map(String.init))
    }

    private static let scriptKeywords = """
        async await break case catch class const continue debugger default delete do else export \
        extends false finally for from function get if import in instanceof let new null of return set \
        static super switch this throw true try typeof undefined var void while with yield
        """
    private static let typedKeywords = scriptKeywords + " " + """
        abstract as asserts declare enum implements infer interface is keyof namespace private \
        protected public readonly satisfies type override
        """
    private static let typedTypes = "any bigint boolean never number object string symbol unknown"

    static let all: [String: AIEGrammar] = Dictionary(uniqueKeysWithValues: [
        AIEGrammar(name: "javascript", keywords: words(scriptKeywords)),
        AIEGrammar(name: "jsx", keywords: words(scriptKeywords)),
        AIEGrammar(name: "typescript", keywords: words(typedKeywords), types: words(typedTypes)),
        AIEGrammar(name: "tsx", keywords: words(typedKeywords), types: words(typedTypes)),
        AIEGrammar(
            name: "python",
            keywords: words("""
                False None True and as assert async await break case class continue def del elif else \
                except finally for from global if import in is lambda match nonlocal not or pass raise \
                return try while with yield
                """),
            types: words("bool bytes dict float frozenset int list object set str tuple"),
            lineComment: "#",
            blockComments: false
        ),
        AIEGrammar(
            name: "sql",
            keywords: words("""
                add all alter and any as asc between by case check column constraint create cross \
                database default delete desc distinct drop else end exists false foreign from full \
                group having if in index inner insert into is join key left like limit not null offset \
                on or order outer over partition primary references returning right select set table \
                then true union unique update using values view when where with
                """),
            types: words("""
                bigint blob boolean char date datetime decimal double float int integer json jsonb \
                numeric real serial smallint text time timestamp uuid varchar
                """),
            lineComment: "--",
            capitalTypes: false
        ),
        AIEGrammar(
            name: "kotlin",
            keywords: words("""
                abstract actual annotation as break by catch class companion const constructor \
                continue crossinline data do else enum expect external false final finally for fun get \
                if import in infix init inline inner interface internal is lateinit noinline null \
                object open operator out override package private protected public reified return \
                sealed set super suspend tailrec this throw true try typealias val value var vararg \
                when where while
                """),
            nestedComments: true
        ),
        AIEGrammar(
            name: "swift",
            keywords: words("""
                Any Self actor as associatedtype async await break case catch class continue \
                convenience default defer deinit do else enum extension fallthrough false fileprivate \
                final for func guard if import in indirect init inout internal is lazy let mutating \
                nil nonisolated open operator override private protocol public repeat required \
                rethrows return self some static struct subscript super switch throw throws true try \
                typealias unowned var weak where while
                """),
            nestedComments: true
        ),
        AIEGrammar(
            name: "rust",
            keywords: words("""
                Self as async await break const continue crate dyn else enum extern false fn for if \
                impl in let loop match mod move mut pub ref return self static struct super trait true \
                type unsafe use where while
                """),
            types: words("bool char f32 f64 i8 i16 i32 i64 i128 isize str u8 u16 u32 u64 u128 usize"),
            nestedComments: true
        ),
    ].map { ($0.name, $0) })
}

/// Keywords after which the next identifier names a function.
private let declaresFunction: Set<String> = ["def", "fn", "fun", "func", "function"]

/// Keywords after which "/" starts a regex and "<" starts a JSX element.
private let beforeExpression: Set<String> = [
    "await", "case", "default", "delete", "do", "else", "in", "of", "return", "throw", "typeof",
    "void", "yield",
]

private struct CodeState {
    enum Frame: Equatable {
        /// Ordinary code, counting open braces.
        case code(depth: Int)
        /// Inside `<name ... >`.
        case tag(closing: Bool)
        /// Text between an opening and a closing JSX tag.
        case children
    }

    let grammar: AIEGrammar
    var i: Int
    var stack: [Frame] = [.code(depth: 0)]
    /// Last significant byte, and the keyword if nothing but blanks followed it.
    var last: UInt8?
    var lastWord: String?
    var lineHasToken = false
    var noRegexBefore = 0

    mutating func significant(_ end: Int, _ lastByte: UInt8, word: String? = nil) {
        i = end
        last = lastByte
        lastWord = word
        lineHasToken = true
    }

    var expressionPosition: Bool {
        guard let last else { return true }
        if let lastWord { return beforeExpression.contains(lastWord) }
        return isOneOf(last, "(,=:[!&|?{};+-*%<>~^")
    }
}

extension AIELexer {
    mutating func code(_ grammar: AIEGrammar, from: Int) {
        var state = CodeState(grammar: grammar, i: from)
        while state.i < end {
            switch state.stack[state.stack.count - 1] {
            case .code: codeStep(&state)
            case .tag(let closing): tagStep(&state, closing: closing)
            case .children: childrenStep(&state)
            }
        }
    }

    private mutating func codeStep(_ state: inout CodeState) {
        let i = state.i
        let c = bytes[i]
        let grammar = state.grammar
        if isSpace(c) {
            if c == 10 { state.lineHasToken = false }
            state.i += 1
            return
        }
        if has(grammar.lineComment, at: i) {
            state.i = lineEnd(i)
            mark(.comment, i, state.i)
            return
        }
        if grammar.blockComments, c == ascii("/"), at(i + 1) == ascii("*") {
            state.i = blockCommentEnd(i, nested: grammar.nestedComments)
            mark(.comment, i, state.i)
            return
        }
        if string(&state) { return }
        if isDigit(c) || (c == ascii(".") && isDigit(at(i + 1)) && !(i > 0 && isIdentifierPart(at(i - 1), grammar))) {
            let next = numberEnd(i)
            mark(.number, i, next)
            state.significant(next, ascii("0"))
            return
        }
        if isIdentifierStart(c, grammar) {
            identifier(&state)
            return
        }
        if c == ascii("@"), annotation(&state) { return }
        if grammar.isJSX, c == ascii("<"), openTag(&state) { return }
        if case .code(let depth) = state.stack[state.stack.count - 1] {
            if c == ascii("{") {
                state.stack[state.stack.count - 1] = .code(depth: depth + 1)
            } else if c == ascii("}") {
                if depth > 0 {
                    state.stack[state.stack.count - 1] = .code(depth: depth - 1)
                } else if state.stack.count > 1 {
                    state.stack.removeLast()
                }
            }
        }
        state.significant(i + 1, c)
    }

    private func blockCommentEnd(_ i: Int, nested: Bool) -> Int {
        var depth = 1
        var j = i + 2
        while j < end {
            if bytes[j] == ascii("*"), at(j + 1) == ascii("/") {
                j += 2
                depth -= 1
                if depth == 0 { return j }
            } else if nested, bytes[j] == ascii("/"), at(j + 1) == ascii("*") {
                j += 2
                depth += 1
            } else {
                j += 1
            }
        }
        return end
    }

    /// Consumes a string (or string-like literal) starting here, if there is one.
    private mutating func string(_ state: inout CodeState) -> Bool {
        let i = state.i
        let c = bytes[i]
        let double = c == ascii("\""), single = c == ascii("'")
        var close: Int?
        switch state.grammar.name {
        case "python":
            close = pythonStringEnd(i)
        case "sql":
            if single {
                close = sqlStringEnd(i)
            } else if double || c == ascii("`") {
                // Quoted identifiers are plain, so keywords inside stay unmarked.
                state.significant(quotedEnd(i, escapes: false), c)
                return true
            }
        case "kotlin":
            if has("\"\"\"", at: i) {
                close = delimitedEnd(i + 3, "\"\"\"", escapes: false)
            } else if double || single {
                close = quotedEnd(i)
            }
        case "swift":
            if has("\"\"\"", at: i) {
                close = delimitedEnd(i + 3, "\"\"\"", escapes: true)
            } else if double {
                close = quotedEnd(i)
            } else if c == ascii("#") {
                swiftHash(&state)
                return true
            }
        case "rust":
            if single {
                rustQuote(&state)
                return true
            } else if double {
                close = quotedEnd(i, multiline: true)
            } else if c == ascii("r") || c == ascii("b") || c == ascii("c") {
                close = rustPrefixedEnd(i)
            }
        default:
            if double || single {
                close = quotedEnd(i)
            } else if c == ascii("`") {
                close = quotedEnd(i, multiline: true)
            } else if c == ascii("/"), i >= state.noRegexBefore, state.expressionPosition {
                close = regexEnd(i, &state.noRegexBefore)
            }
        }
        guard let close else { return false }
        mark(.string, i, close)
        state.significant(close, ascii("\""))
        return true
    }

    private func delimitedEnd(_ from: Int, _ delimiter: String, escapes: Bool) -> Int {
        var j = from
        while j < end {
            if escapes, bytes[j] == ascii("\\") {
                j += 2
            } else if has(delimiter, at: j) {
                return j + delimiter.utf8.count
            } else {
                j += 1
            }
        }
        return end
    }

    private func pythonStringEnd(_ i: Int) -> Int? {
        var j = i
        while j < end, j - i < 2, isOneOf(bytes[j], "rRbBuUfF") { j += 1 }
        guard at(j) == ascii("\"") || at(j) == ascii("'") else { return nil }
        let triple = at(j) == ascii("\"") ? "\"\"\"" : "'''"
        return has(triple, at: j) ? delimitedEnd(j + 3, triple, escapes: true) : quotedEnd(j)
    }

    private func sqlStringEnd(_ i: Int) -> Int {
        var j = i + 1
        while j < end {
            if bytes[j] != ascii("'") {
                j += 1
            } else if at(j + 1) == ascii("'") {
                j += 2
            } else {
                return j + 1
            }
        }
        return end
    }

    /// The closing quote followed by `hashes` `#` characters.
    private func rawEnd(_ from: Int, hashes: Int) -> Int {
        var j = from
        while j < end {
            if bytes[j] == ascii("\"") {
                var count = 0
                while count < hashes, at(j + 1 + count) == ascii("#") { count += 1 }
                if count == hashes { return j + 1 + hashes }
            }
            j += 1
        }
        return end
    }

    private mutating func swiftHash(_ state: inout CodeState) {
        let i = state.i
        var j = i
        while at(j) == ascii("#") { j += 1 }
        let hashes = j - i
        if at(j) == ascii("\"") {
            let close = rawEnd(j + 1, hashes: hashes)
            mark(.string, i, close)
            state.significant(close, ascii("\""))
        } else if hashes == 1, isIdentifierStart(at(j), state.grammar) {
            while j < end, isIdentifierPart(bytes[j], state.grammar) { j += 1 }
            mark(.keyword, i, j)
            state.significant(j, ascii("a"))
        } else {
            state.significant(j, ascii("#"))
        }
    }

    private func rustPrefixedEnd(_ i: Int) -> Int? {
        var j = i
        if bytes[j] == ascii("b") || bytes[j] == ascii("c") { j += 1 }
        if at(j) == ascii("r") {
            var k = j + 1
            while at(k) == ascii("#") { k += 1 }
            return at(k) == ascii("\"") ? rawEnd(k + 1, hashes: k - j - 1) : nil
        }
        guard j > i, at(j) == ascii("\"") || (bytes[i] == ascii("b") && at(j) == ascii("'")) else { return nil }
        return quotedEnd(j, multiline: at(j) == ascii("\""))
    }

    /// A character literal or a lifetime.
    private mutating func rustQuote(_ state: inout CodeState) {
        let i = state.i
        let next = at(i + 1)
        let width = next < 0xC0 ? 1 : next < 0xE0 ? 2 : next < 0xF0 ? 3 : 4
        var close: Int?
        if next == ascii("\\") {
            close = quotedEnd(i)
        } else if at(i + 1 + width) == ascii("'"), next != 10 {
            close = i + 2 + width
        }
        if let close {
            mark(.string, i, close)
            state.significant(close, ascii("\""))
        } else if isIdentifierStart(next, state.grammar) {
            var j = i + 1
            while j < end, isIdentifierPart(bytes[j], state.grammar) { j += 1 }
            mark(.type, i, j)
            state.significant(j, ascii("a"))
        } else {
            state.significant(i + 1, ascii("'"))
        }
    }

    private func regexEnd(_ i: Int, _ deadUntil: inout Int) -> Int? {
        var j = i + 1
        var inClass = false
        while j < end, bytes[j] != 10 {
            let c = bytes[j]
            if c == ascii("\\") {
                j += 1
            } else if c == ascii("[") {
                inClass = true
            } else if c == ascii("]") {
                inClass = false
            } else if c == ascii("/"), !inClass {
                j += 1
                while j < end, isLetter(bytes[j]) { j += 1 }
                return j
            }
            j += 1
        }
        deadUntil = j
        return nil
    }

    private func numberEnd(_ i: Int) -> Int {
        var j = i
        func consumeSuffix() {
            while j < end, isASCIIAlnum(bytes[j]) || bytes[j] == ascii("_") { j += 1 }
        }
        func consumeDigits() {
            while j < end, isDigit(bytes[j]) || bytes[j] == ascii("_") { j += 1 }
        }
        if bytes[j] == ascii("0"), isOneOf(at(j + 1), "xXbBoO") {
            j += 2
            consumeSuffix()
            return j
        }
        consumeDigits()
        if at(j) == ascii("."), isDigit(at(j + 1)) {
            j += 1
            consumeDigits()
        }
        if isOneOf(at(j), "eE") {
            let sign = isOneOf(at(j + 1), "+-") ? 1 : 0
            if isDigit(at(j + 1 + sign)) {
                j += 1 + sign
                consumeDigits()
            }
        }
        // Suffixes such as 10L, 1.5f, 10n, 3u32.
        consumeSuffix()
        return j
    }

    private func isIdentifierStart(_ c: UInt8, _ grammar: AIEGrammar) -> Bool {
        isLetter(c) || c == ascii("_") || (c == ascii("$") && grammar.isScript)
    }

    private func isIdentifierPart(_ c: UInt8, _ grammar: AIEGrammar) -> Bool {
        isIdentifierStart(c, grammar) || isDigit(c)
    }

    private mutating func identifier(_ state: inout CodeState) {
        let i = state.i
        let grammar = state.grammar
        var j = i + 1
        while j < end, isIdentifierPart(bytes[j], grammar) { j += 1 }
        let text = word(i, j)
        let nextChar = at(skipBlanks(j, end))
        let member = state.last == ascii(".") && !(i >= 2 && at(i - 2) == ascii("."))
        let objectKey = grammar.isScript && nextChar == ascii(":")
            && (state.last == ascii("{") || state.last == ascii(","))
        let key = grammar.name == "sql" ? text.lowercased() : text
        let declared = state.lastWord.map(declaresFunction.contains) == true && nextChar != ascii(".")
        let macro = grammar.name == "rust" && at(j) == ascii("!") && at(j + 1) != ascii("=")
        var kind = AIEToken.Kind.plain
        if macro {
            kind = .function
        } else if grammar.keywords.contains(key), !member, !objectKey {
            kind = .keyword
        } else if declared {
            kind = .function
        } else if grammar.types.contains(key) {
            kind = .type
        } else if grammar.capitalTypes, isUpper(bytes[i]), j - i == 1 || bytes[i..<j].contains(where: isLower) {
            kind = .type
        } else if nextChar == ascii("(") {
            kind = .function
        }
        if macro { j += 1 }
        mark(kind, i, j)
        state.significant(j, ascii("a"), word: kind == .keyword ? key : nil)
    }

    /// Annotations, attributes and decorators.
    private mutating func annotation(_ state: inout CodeState) -> Bool {
        let i = state.i
        guard isIdentifierStart(at(i + 1), state.grammar) else { return false }
        let kind: AIEToken.Kind
        switch state.grammar.name {
        case "kotlin": kind = .type
        case "swift": kind = .keyword
        case "python" where !state.lineHasToken: kind = .function
        default: return false
        }
        var j = i + 1
        while j < end, isIdentifierPart(bytes[j], state.grammar) || bytes[j] == ascii(".") { j += 1 }
        mark(kind, i, j)
        state.significant(j, ascii("a"))
        return true
    }

    // MARK: JSX

    private func isTagNamePart(_ c: UInt8) -> Bool {
        isLetter(c) || isDigit(c) || isOneOf(c, "_-.:$")
    }

    private func tagNameEnd(_ from: Int) -> Int {
        var j = from
        while j < end, isTagNamePart(bytes[j]) { j += 1 }
        return j
    }

    private mutating func openTag(_ state: inout CodeState) -> Bool {
        let i = state.i
        let next = at(i + 1)
        guard state.expressionPosition, isLetter(next) || next == ascii(">") else { return false }
        let nameEnd = tagNameEnd(i + 1)
        if state.grammar.name == "tsx" {
            // "<T,>(" and "<T extends X>(" are generics, not elements.
            let k = skipSpaces(nameEnd)
            if at(k) == ascii(",") || (k > nameEnd && has("extends ", at: k)) { return false }
        }
        tagStart(&state, nameStart: i + 1, nameEnd: nameEnd, closing: false)
        return true
    }

    private mutating func tagStart(_ state: inout CodeState, nameStart: Int, nameEnd: Int, closing: Bool) {
        let capital = nameEnd > nameStart && (isUpper(at(nameStart)) || bytes[nameStart..<nameEnd].contains(ascii(".")))
        mark(capital ? .type : .keyword, nameStart, nameEnd)
        state.i = nameEnd
        state.stack.append(.tag(closing: closing))
    }

    private mutating func tagStep(_ state: inout CodeState, closing: Bool) {
        let i = state.i
        let c = bytes[i]
        if c == ascii(">") || (c == ascii("/") && at(i + 1) == ascii(">")) {
            state.i = c == ascii(">") ? i + 1 : i + 2
            state.stack.removeLast()
            if c == ascii(">") {
                if !closing {
                    state.stack.append(.children)
                } else if state.stack.last == .children {
                    state.stack.removeLast()
                }
            }
            state.last = ascii(")")
            state.lastWord = nil
        } else if c == ascii("{") {
            openExpression(&state)
        } else if c == ascii("\"") || c == ascii("'") {
            state.i = quotedEnd(i, multiline: true, escapes: false)
            mark(.string, i, state.i)
        } else if c == ascii("/"), at(i + 1) == ascii("*") {
            state.i = blockCommentEnd(i, nested: false)
            mark(.comment, i, state.i)
        } else if isLetter(c) || c == ascii("_") {
            state.i = tagNameEnd(i + 1)
            mark(.function, i, state.i)
        } else {
            state.i = i + 1
        }
    }

    private func openExpression(_ state: inout CodeState) {
        state.i += 1
        state.last = ascii("{")
        state.lastWord = nil
        state.stack.append(.code(depth: 0))
    }

    private mutating func childrenStep(_ state: inout CodeState) {
        let i = state.i
        let c = bytes[i]
        let next = at(i + 1)
        if c == ascii("{") {
            openExpression(&state)
        } else if c == ascii("<"), next == ascii("/") || next == ascii(">") || isLetter(next) {
            let nameStart = next == ascii("/") ? i + 2 : i + 1
            tagStart(&state, nameStart: nameStart, nameEnd: tagNameEnd(nameStart), closing: next == ascii("/"))
        } else {
            var j = i + 1
            while j < end, bytes[j] != ascii("<"), bytes[j] != ascii("{") { j += 1 }
            state.i = j
        }
    }
}
