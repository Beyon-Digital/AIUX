import Foundation

// json, yaml, diff and bash.

private let yamlConstants: Set<String> = ["true", "false", "null", "yes", "no", "on", "off", "~"]

private let bashKeywords: Set<String> = [
    "case", "do", "done", "elif", "else", "esac", "export", "fi", "for", "function", "if", "in",
    "local", "readonly", "return", "select", "then", "time", "until", "while",
]

/// Keywords that are followed by another command.
private let bashCommandPrefixes: Set<String> = ["do", "elif", "else", "if", "then", "time", "until", "while"]

extension AIELexer {
    mutating func json() {
        var i = 0
        while i < end {
            let c = bytes[i]
            let next = at(i + 1)
            var j = i + 1
            if c == ascii("\"") {
                j = quotedEnd(i)
                mark(at(skipSpaces(j)) == ascii(":") ? .function : .string, i, j)
            } else if c == ascii("/"), next == ascii("/") {
                j = lineEnd(i)
                mark(.comment, i, j)
            } else if c == ascii("/"), next == ascii("*") {
                j = after("*/", from: i + 2)
                mark(.comment, i, j)
            } else if isDigit(c) || (c == ascii("-") && isDigit(next)) {
                while j < end, isDigit(bytes[j]) || isOneOf(bytes[j], ".eE+-") { j += 1 }
                mark(.number, i, j)
            } else if isLetter(c) {
                while j < end, isLetter(bytes[j]) || isDigit(bytes[j]) { j += 1 }
                if ["true", "false", "null"].contains(word(i, j)) { mark(.keyword, i, j) }
            }
            i = j
        }
    }

    // MARK: - YAML

    /// End of a quoted scalar body from `from` within the line, or nil while it stays open.
    private func yamlClosing(_ from: Int, _ stop: Int, _ quote: UInt8) -> Int? {
        var j = from
        while j < stop {
            if quote == ascii("\""), bytes[j] == ascii("\\") {
                j += 2
            } else if bytes[j] != quote {
                j += 1
            } else if quote == ascii("'"), j + 1 < stop, bytes[j + 1] == quote {
                j += 2
            } else {
                return j + 1
            }
        }
        return nil
    }

    private func isYAMLNumber(_ from: Int, _ to: Int) -> Bool {
        var j = from
        func digits(_ matches: (UInt8) -> Bool = isDigit) -> Bool {
            let start = j
            while j < to, matches(bytes[j]) { j += 1 }
            return j > start
        }
        if j < to, isOneOf(bytes[j], "+-") { j += 1 }
        if j + 1 < to, bytes[j] == ascii("0"), bytes[j + 1] == ascii("x") {
            j += 2
            return digits { isDigit($0) || isOneOf($0, "abcdefABCDEF") } && j == to
        }
        guard digits() else { return false }
        if j < to, bytes[j] == ascii(".") {
            j += 1
            if !digits() { return false }
        }
        if j < to, isOneOf(bytes[j], "eE") {
            j += 1
            if j < to, isOneOf(bytes[j], "+-") { j += 1 }
            if !digits() { return false }
        }
        return j == to
    }

    mutating func yaml() {
        var start = 0
        var quote: UInt8?
        var blockIndent = -1
        var flow = 0
        while start <= end {
            let stop = lineEnd(start)
            var i = start
            func separates(_ j: Int) -> Bool {
                j < stop && bytes[j] == ascii(":")
                    && (j + 1 >= stop || isBlank(bytes[j + 1]) || (flow > 0 && isOneOf(bytes[j + 1], ",]}")))
            }
            if let open = quote {
                let close = yamlClosing(i, stop, open)
                mark(.string, i, close ?? stop)
                i = close ?? stop
                if close != nil { quote = nil }
            }
            let first = skipBlanks(start, stop)
            if blockIndent >= 0, i == start {
                if first == stop || first - start > blockIndent {
                    mark(.string, i, stop)
                    i = stop
                } else {
                    blockIndent = -1
                }
            }
            if i == start, first == start, stop - start >= 3,
               has("---", at: start) || has("...", at: start),
               stop - start == 3 || bytes[start + 3] == 32 {
                mark(.keyword, start, start + 3)
                i = start + 3
            }
            while i < stop {
                let c = bytes[i]
                let next: UInt8 = i + 1 < stop ? bytes[i + 1] : 32
                var j = i + 1
                if isBlank(c) {
                } else if c == ascii("#"), i == start || isBlank(bytes[i - 1]) {
                    j = stop
                    mark(.comment, i, j)
                } else if c == ascii("\"") || c == ascii("'") {
                    if let close = yamlClosing(i + 1, stop, c) {
                        j = close
                        mark(separates(skipBlanks(close, stop)) ? .function : .string, i, j)
                    } else {
                        quote = c
                        j = stop
                        mark(.string, i, j)
                    }
                } else if c == ascii("-") || c == ascii("?"), next == 32 {
                } else if c == ascii("[") || c == ascii("{") {
                    flow += 1
                } else if c == ascii("]") || c == ascii("}"), flow > 0 {
                    flow -= 1
                } else if c == ascii(",") || (c == ascii(":") && (isBlank(next) || flow > 0)) {
                } else if isOneOf(c, "&*!") {
                    while j < stop, !isSpace(bytes[j]), !isOneOf(bytes[j], ",[]{}") { j += 1 }
                    mark(.type, i, j)
                } else if c == ascii("|") || c == ascii(">") {
                    while j < stop, isOneOf(bytes[j], "+-") || isDigit(bytes[j]) { j += 1 }
                    let rest = skipBlanks(j, stop)
                    if rest == stop || bytes[rest] == ascii("#") {
                        // The owning key's column: leading "- " markers do not count.
                        var key = first
                        while key < i, bytes[key] == ascii("-"), at(key + 1) == 32 {
                            let following = skipBlanks(key + 1, i)
                            if following == i { break }
                            key = following
                        }
                        blockIndent = key - start
                    }
                } else {
                    j = i
                    while j < stop {
                        if separates(j) { break }
                        if bytes[j] == ascii("#"), j > i, isBlank(bytes[j - 1]) { break }
                        if flow > 0, isOneOf(bytes[j], ",[]{}") { break }
                        j += 1
                    }
                    let key = separates(j)
                    while j > i + 1, isBlank(bytes[j - 1]) { j -= 1 }
                    // Always advance, so a lone ":" cannot loop.
                    j = max(j, i + 1)
                    if key {
                        mark(.function, i, j)
                    } else if j - i <= 5, yamlConstants.contains(word(i, j).lowercased()) {
                        mark(.keyword, i, j)
                    } else if j - i <= 64, isYAMLNumber(i, j) {
                        mark(.number, i, j)
                    }
                }
                i = j
            }
            start = stop + 1
        }
    }

    // MARK: - Diff

    mutating func diff() {
        let headers = ["diff ", "index ", "new file", "deleted file", "rename ", "similarity "]
        var start = 0
        var previousOldHeader = false
        while start <= end {
            let stop = lineEnd(start)
            let oldHeader = has("--- ", at: start) && has("+++ ", at: stop + 1)
            let newHeader = previousOldHeader && has("+++ ", at: start)
            var kind = AIEToken.Kind.plain
            if oldHeader || newHeader || headers.contains(where: { has($0, at: start) }) {
                kind = .comment
            } else if has("@@", at: start) {
                kind = .function
            } else if has("+", at: start) {
                kind = .string
            } else if has("-", at: start) {
                kind = .keyword
            }
            previousOldHeader = oldHeader
            mark(kind, start, stop)
            start = stop + 1
        }
    }

    // MARK: - Shell

    mutating func bash() {
        let breaks = " \t\n;|&()<>\"'`$"
        var i = 0
        var command = true
        var heredocs: [String] = []
        var nextHeredoc = 0
        var brace = AIEFinder("}")
        var lineStop = -1
        func isVariable(_ c: UInt8) -> Bool { isLetter(c) || isDigit(c) || c == ascii("_") }

        while i < end {
            let c = bytes[i]
            let next = at(i + 1)
            var j = i + 1
            if c == 10 {
                command = true
                // Bodies of the heredocs opened on the line that just ended.
                while nextHeredoc < heredocs.count, j < end {
                    let delimiter = heredocs[nextHeredoc]
                    nextHeredoc += 1
                    while j < end {
                        let stop = lineEnd(j)
                        let done = word(j, stop).trimmingCharacters(in: .whitespaces) == delimiter
                        mark(.string, j, stop)
                        j = stop
                        if j < end, !done || nextHeredoc < heredocs.count { j += 1 }
                        if done { break }
                    }
                }
            } else if isBlank(c) {
            } else if c == ascii("\\") {
                j = i + 2
            } else if c == ascii("#"), i == 0 || isOneOf(bytes[i - 1], " \t\n;|&(") {
                j = lineEnd(i)
                mark(.comment, i, j)
            } else if c == ascii("'") {
                j = quotedEnd(i, multiline: true, escapes: false)
                mark(.string, i, j)
                command = false
            } else if c == ascii("\"") || c == ascii("`") {
                j = quotedEnd(i, multiline: true)
                mark(.string, i, j)
                command = false
            } else if c == ascii("$"), next == ascii("'") {
                j = quotedEnd(i + 1, multiline: true)
                mark(.string, i, j)
                command = false
            } else if c == ascii("$"), next == ascii("{") {
                if lineStop < i { lineStop = lineEnd(i) }
                if let close = brace.next(in: bytes, from: i + 2, limit: lineStop) {
                    j = close + 1
                    mark(.type, i, j)
                } else {
                    j = i + 2
                }
                command = false
            } else if c == ascii("$"), next == ascii("(") {
                j = i + 2
                command = true
            } else if c == ascii("$") {
                while j < end, isVariable(bytes[j]) { j += 1 }
                if j == i + 1, isOneOf(at(j), "@*#?!$-") { j += 1 }
                if j > i + 1 { mark(.type, i, j) }
                command = false
            } else if c == ascii("<"), next == ascii("<") {
                if at(i + 2) == ascii("<") {
                    j = i + 3
                } else {
                    var k = i + 2
                    if isOneOf(at(k), "-~") { k += 1 }
                    k = skipBlanks(k, end)
                    let quote = at(k) == ascii("'") || at(k) == ascii("\"") ? at(k) : 0
                    if quote != 0 { k += 1 }
                    var stop = k
                    if isLetter(at(stop)) || at(stop) == ascii("_") {
                        while stop < end, isVariable(bytes[stop]) { stop += 1 }
                        heredocs.append(word(k, stop))
                        if quote != 0, at(stop) == quote { stop += 1 }
                        mark(.string, quote != 0 ? k - 1 : k, stop)
                        j = stop
                    } else {
                        j = i + 2
                    }
                }
            } else if isOneOf(c, ";|&()") {
                command = true
            } else if c == ascii("<") || c == ascii(">") {
            } else {
                while j < end, !isOneOf(bytes[j], breaks), bytes[j] != ascii("\\") { j += 1 }
                let text = word(i, j)
                let assignment = command && j > i + 1 && bytes[i..<j].contains(ascii("="))
                    && (isLetter(c) || c == ascii("_"))
                var kind = AIEToken.Kind.plain
                if assignment {
                } else if bashKeywords.contains(text), command || text == "in" || text == "do" {
                    kind = .keyword
                } else if bytes[i..<j].allSatisfy(isDigit) {
                    kind = .number
                } else if command, isLetter(c) || isOneOf(c, "_./") {
                    kind = .function
                }
                mark(kind, i, j)
                if !assignment { command = kind == .keyword && bashCommandPrefixes.contains(text) }
            }
            i = j
        }
    }
}
