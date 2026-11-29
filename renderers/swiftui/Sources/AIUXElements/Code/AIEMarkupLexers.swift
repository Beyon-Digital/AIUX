import Foundation

// html, css and markdown.

/// At-rules whose block holds rules rather than declarations.
private let nestingAtRules: Set<String> = [
    "media", "supports", "keyframes", "-webkit-keyframes", "layer", "container", "document",
]

extension AIELexer {
    mutating func html() {
        var i = 0
        while i < end {
            let c = bytes[i]
            var j = i + 1
            if has("<!--", at: i) {
                j = after("-->", from: i + 4)
                mark(.comment, i, j)
            } else if has("<!", at: i) || has("<?", at: i) {
                j = after(">", from: i + 2)
                mark(.keyword, i, j)
            } else if c == ascii("<") {
                let nameStart = at(i + 1) == ascii("/") ? i + 2 : i + 1
                if isLetter(at(nameStart)) { j = tag(nameStart: nameStart, closing: nameStart == i + 2) }
            } else if c == ascii("&") {
                var k = i + 1
                while k < end, k - i < 32, isASCIIAlnum(bytes[k]) || bytes[k] == ascii("#") { k += 1 }
                if at(k) == ascii(";"), k > i + 1 {
                    j = k + 1
                    mark(.number, i, j)
                }
            }
            i = j
        }
    }

    /// Lexes from a tag name to the end of the tag, plus any script or style body.
    private mutating func tag(nameStart: Int, closing: Bool) -> Int {
        var j = nameStart
        while j < end, isLetter(bytes[j]) || isDigit(bytes[j]) || isOneOf(bytes[j], "-:") { j += 1 }
        let name = word(nameStart, j).lowercased()
        mark(.keyword, nameStart, j)
        var value = false
        var selfClosing = false
        var i = j
        while i < end, bytes[i] != ascii("<") {
            let c = bytes[i]
            if c == ascii(">") {
                i += 1
                guard !closing, !selfClosing, name == "script" || name == "style" else { return i }
                let closer = "</" + name
                var close = i
                while close < end, !has(closer, at: close, ignoringCase: true) { close += 1 }
                let outer = end
                end = close
                if name == "style" {
                    css(from: i)
                } else if let grammar = AIEGrammar.all["javascript"] {
                    code(grammar, from: i)
                }
                end = outer
                return close
            }
            selfClosing = c == ascii("/")
            var k = i + 1
            if isSpace(c) {
            } else if c == ascii("=") {
                value = true
            } else if c == ascii("\"") || c == ascii("'") {
                k = quotedEnd(i, multiline: true, escapes: false)
                mark(.string, i, k)
                value = false
            } else if c == ascii("/"), !value {
            } else {
                while k < end, !isSpace(bytes[k]), !isOneOf(bytes[k], "><"),
                      value || !isOneOf(bytes[k], "=/\"'") {
                    k += 1
                }
                mark(value ? .string : .function, i, k)
                value = false
            }
            i = k
        }
        return i
    }

    mutating func css(from: Int) {
        var i = from
        var blocks: [Bool] = [] // true when the block holds declarations
        var atRule: String?
        var inValue = false
        func isName(_ c: UInt8) -> Bool { isLetter(c) || isDigit(c) || c == ascii("-") || c == ascii("_") }
        func nameEnd(_ from: Int) -> Int {
            var j = from
            while isName(at(j)) { j += 1 }
            return j
        }
        while i < end {
            let c = bytes[i]
            let next = at(i + 1)
            let declarations = blocks.last == true
            var j = i + 1
            if isSpace(c) {
            } else if c == ascii("/"), next == ascii("*") {
                j = after("*/", from: i + 2)
                mark(.comment, i, j)
            } else if c == ascii("\"") || c == ascii("'") {
                j = quotedEnd(i)
                mark(.string, i, j)
            } else if c == ascii("@"), isLetter(next) || next == ascii("-") {
                j = nameEnd(i + 1)
                atRule = word(i + 1, j).lowercased()
                mark(.keyword, i, j)
            } else if c == ascii("{") {
                blocks.append(!(atRule.map(nestingAtRules.contains) ?? false))
                atRule = nil
                inValue = false
            } else if c == ascii("}") || c == ascii(";") {
                if c == ascii("}"), !blocks.isEmpty { blocks.removeLast() }
                atRule = nil
                inValue = false
            } else if c == ascii(":"), declarations {
                inValue = true
            } else if c == ascii("!"), isLetter(next) {
                j = nameEnd(i + 1)
                mark(.keyword, i, j)
            } else if c == ascii("#"), isName(next) {
                j = nameEnd(i + 1)
                mark(inValue ? .number : .function, i, j)
            } else if isDigit(c) || (c == ascii(".") && isDigit(next))
                        || (isOneOf(c, "-+") && (isDigit(next) || next == ascii("."))) {
                while isDigit(at(j)) || at(j) == ascii(".") { j += 1 }
                while isLetter(at(j)) || at(j) == ascii("%") { j += 1 }
                mark(.number, i, j)
            } else if c == ascii("."), !inValue, atRule == nil, isName(next) {
                j = nameEnd(i + 1)
                mark(.function, i, j)
            } else if c == ascii(":"), !inValue, atRule == nil {
                j = nameEnd(next == ascii(":") ? i + 2 : i + 1)
                mark(.function, i, j)
            } else if isName(c) {
                j = nameEnd(i)
                let following = at(skipBlanks(j, end))
                var kind = AIEToken.Kind.plain
                if following == ascii("(") {
                    kind = .function
                } else if inValue {
                } else if declarations {
                    kind = following == ascii(":") ? .keyword : .type
                } else if atRule == nil {
                    kind = .type
                }
                mark(kind, i, j)
            }
            i = j
        }
    }

    mutating func markdown() {
        var tick = AIEFinder("`")
        var stars = AIEFinder("**")
        var bracket = AIEFinder("]")
        var paren = AIEFinder(")")
        var fence: (marker: UInt8, length: Int)?
        var start = 0
        while start <= end {
            let stop = lineEnd(start)
            let first = skipBlanks(start, stop)
            let c: UInt8 = first < stop ? bytes[first] : 0
            if let open = fence {
                var j = first
                while j < stop, bytes[j] == open.marker { j += 1 }
                let closes = j - first >= open.length && skipBlanks(j, stop) == stop
                mark(closes ? .comment : .string, start, stop)
                if closes { fence = nil }
            } else if has("```", at: first) || has("~~~", at: first) {
                var j = first
                while j < stop, bytes[j] == c { j += 1 }
                fence = (c, j - first)
                mark(.comment, start, stop)
            } else {
                var hashes = first
                while hashes < stop, bytes[hashes] == ascii("#") { hashes += 1 }
                let level = hashes - first
                if level >= 1, level <= 6, hashes == stop || bytes[hashes] == 32 {
                    mark(.keyword, start, stop)
                } else if c == ascii(">") || isThematicBreak(first, stop) {
                    mark(.comment, start, stop)
                } else {
                    var i = start
                    var marker = first
                    if isOneOf(c, "-*+") {
                        marker += 1
                    } else {
                        while marker < stop, isDigit(bytes[marker]) { marker += 1 }
                        if marker > first, marker < stop, isOneOf(bytes[marker], ".)") {
                            marker += 1
                        } else {
                            marker = first
                        }
                    }
                    if marker > first, marker < stop, bytes[marker] == 32 {
                        mark(.number, first, marker)
                        i = marker
                    }
                    while i < stop {
                        if bytes[i] == ascii("`"),
                           let close = tick.next(in: bytes, from: i + 1, limit: stop) {
                            mark(.string, i, close + 1)
                            i = close + 1
                        } else if has("**", at: i),
                                  let close = stars.next(in: bytes, from: i + 2, limit: stop) {
                            mark(.type, i, close + 2)
                            i = close + 2
                        } else if bytes[i] == ascii("["),
                                  let close = bracket.next(in: bytes, from: i + 1, limit: stop),
                                  close + 1 < stop, bytes[close + 1] == ascii("("),
                                  let last = paren.next(in: bytes, from: close + 2, limit: stop) {
                            mark(.function, i, close + 1)
                            mark(.string, close + 1, last + 1)
                            i = last + 1
                        } else {
                            i += 1
                        }
                    }
                }
            }
            start = stop + 1
        }
    }

    private func isThematicBreak(_ first: Int, _ stop: Int) -> Bool {
        guard first < stop, isOneOf(bytes[first], "-*_") else { return false }
        var count = 0
        for i in first..<stop {
            if bytes[i] == bytes[first] { count += 1 } else if !isBlank(bytes[i]) { return false }
        }
        return count >= 3
    }
}
