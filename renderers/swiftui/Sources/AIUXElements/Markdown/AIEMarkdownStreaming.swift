import Foundation

// Pre-pass for streaming text: finish or hide syntax that has not fully
// arrived, so raw markers do not flash. Only the last inline context is
// rewritten. Shared cases: `design/fixtures/markdown/streaming.json`.

private typealias Pre = AIEMarkdownPreprocessor

func aieCloseMarkdown(_ text: String) -> String {
    var source = Substring(text.replacingOccurrences(of: "\r\n", with: "\n"))
    while source.last?.isWhitespace == true { source.removeLast() }
    var lines = source.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)

    var fence: Pre.Fence?
    var openedAt = 0
    var lastFenceLine = -1
    for (index, line) in lines.enumerated() {
        let next = Pre.advance(fence, over: line[...])
        if fence == nil, next != nil {
            openedAt = index
            lastFenceLine = index
        } else if fence != nil, next == nil,
                  !(fence!.quoted && line.first(where: { !$0.isWhitespace }) != ">") {
            lastFenceLine = index
        }
        fence = next
    }

    if let open = fence {
        // Code shows as it arrives; only a half-typed closing fence is hidden.
        let tail = Pre.afterQuote(lines[lines.count - 1][...])
        if lines.count - 1 > openedAt, !tail.isEmpty, tail.count < open.length,
           tail.allSatisfy({ $0 == open.marker }) {
            lines.removeLast()
        }
        return lines.joined(separator: "\n")
    }

    // Hide markers that have no content yet.
    while !lines.isEmpty, lines.count - 1 > lastFenceLine {
        let line = lines[lines.count - 1]
        if let stripped = removingPartialTask(line) {
            lines[lines.count - 1] = stripped
        } else if isLoneMarker(Pre.afterQuote(line[...]).trimmingCharacters(in: .whitespaces)) {
            lines.removeLast()
        } else {
            break
        }
    }
    if lines.isEmpty || lines.count - 1 <= lastFenceLine { return lines.joined(separator: "\n") }

    if Pre.afterQuote(lines[lines.count - 1][...]).first == "|" {
        closeTable(&lines, after: lastFenceLine)
        return lines.joined(separator: "\n")
    }

    var start = lines.count - 1
    while start > lastFenceLine + 1, !startsContext(after: lines[start - 1], lines[start]) { start -= 1 }
    let segment = lines[start...].joined(separator: "\n")
    let first = lines[start]
    let indentedCode = first.hasPrefix("    ")
        && Pre.listMarkerLength(first.drop(while: \.isWhitespace)) == 0
        && (start == 0 || lines[start - 1].allSatisfy(\.isWhitespace))
    if indentedCode || isThematicBreak(segment.trimmingCharacters(in: .whitespacesAndNewlines)) {
        return lines.joined(separator: "\n")
    }

    let prefix = blockPrefixLength(segment[...])
    let closed = String(segment.prefix(prefix)) + closeInline(segment.dropFirst(prefix))
    return (lines[..<start] + [closed]).joined(separator: "\n")
}

/// `- [` or `- [x` without its closing bracket, reduced to the list marker.
private func removingPartialTask(_ line: String) -> String? {
    let body = Pre.afterQuote(line[...])
    let length = Pre.listMarkerLength(body)
    guard length > 0, ["[", "[ ", "[x", "[X"].contains(String(body.dropFirst(length))) else { return nil }
    var result = line[..<body.index(body.startIndex, offsetBy: length)]
    while result.last?.isWhitespace == true { result.removeLast() }
    return String(result)
}

private func isLoneMarker(_ text: String) -> Bool {
    if ["", "-", "*", "+", "`", "``", "~", "~~", "--", "**", "__", "|"].contains(text) { return true }
    if text.allSatisfy({ $0 == "=" }) { return true }
    if text.allSatisfy({ $0 == "#" }) { return text.count <= 6 }
    let digits = text.prefix { $0.isASCII && $0.isNumber }.count
    return digits >= 1 && digits <= 9 && text.count == digits + 1 && (text.last == "." || text.last == ")")
}

private func isHeading(_ text: Substring) -> Bool {
    let level = text.prefix { $0 == "#" }.count
    guard level >= 1, level <= 6, let next = text.dropFirst(level).first else { return false }
    return next == " " || next == "\t"
}

/// Length of the quote, list, task and heading markers in front of the text.
private func blockPrefixLength(_ text: Substring) -> Int {
    var rest = Pre.afterQuote(text)
    let list = Pre.listMarkerLength(rest)
    if list > 0 {
        rest = rest.dropFirst(list)
        let task = Array(rest.prefix(3))
        if task.count == 3, task[0] == "[", " xX".contains(task[1]), task[2] == "]" {
            rest = rest.dropFirst(3).drop { $0 == " " || $0 == "\t" }
        }
    } else if isHeading(rest) {
        rest = rest.drop { $0 == "#" }.drop { $0 == " " || $0 == "\t" }
    }
    return text.distance(from: text.startIndex, to: rest.startIndex)
}

private func isThematicBreak(_ line: String) -> Bool {
    guard let marker = line.first, "-*_".contains(marker) else { return false }
    return line.filter { $0 == marker }.count >= 3
        && line.allSatisfy { $0 == marker || $0 == " " || $0 == "\t" }
}

/// Whether `line` begins its own inline context after `previous`.
private func startsContext(after previous: String, _ line: String) -> Bool {
    if previous.allSatisfy(\.isWhitespace) || line.allSatisfy(\.isWhitespace) { return true }
    let body = Pre.afterQuote(line[...])
    let before = Pre.afterQuote(previous[...])
    func quoted(_ text: String) -> Bool { text.first { !$0.isWhitespace } == ">" }
    return before.isEmpty || isHeading(before) || isHeading(body) || Pre.listMarkerLength(body) > 0
        || body.first == "|" || (quoted(line) && !quoted(previous))
}

// MARK: - Tables

/// A table needs its delimiter row before it parses, so one is supplied while
/// it is on the way.
private func closeTable(_ lines: inout [String], after lastFenceLine: Int) {
    var start = lines.count - 1
    while start - 1 > lastFenceLine, Pre.afterQuote(lines[start - 1][...]).first == "|" { start -= 1 }
    let count = lines.count - start
    let delimiterPending = count == 2
        && Pre.afterQuote(lines[lines.count - 1][...]).allSatisfy { "|: \t-".contains($0) }
    if !delimiterPending { lines[lines.count - 1] = closeCell(lines[lines.count - 1]) }
    // Foundation shows a row without any cell text as a literal pipe.
    if count > 2, Pre.afterQuote(lines[lines.count - 1][...]) == "|" { lines.removeLast() }
    guard count == 1 || delimiterPending else { return }

    var header = lines[start]
    while header.last?.isWhitespace == true { header.removeLast() }
    if !header.hasSuffix("|") || header.hasSuffix("\\|") { header += " |" }
    lines[start] = header
    let body = Pre.afterQuote(header[...])
    let prefix = String(header[..<body.startIndex])
    let columns = max(cells(body).count, 1)
    let typed = delimiterPending ? cells(Pre.afterQuote(lines[lines.count - 1][...])) : []
    let complete = typed.count == columns && typed.allSatisfy(isDelimiterCell)
    let delimiter = complete ? lines[lines.count - 1] : prefix + "|" + String(repeating: "---|", count: columns)
    if delimiterPending {
        lines[lines.count - 1] = delimiter
    } else {
        lines.append(delimiter)
    }
}

private func isDelimiterCell(_ cell: Substring) -> Bool {
    var core = Substring(cell.trimmingCharacters(in: .whitespaces))
    if core.first == ":" { core = core.dropFirst() }
    if core.last == ":" { core = core.dropLast() }
    return !core.isEmpty && core.allSatisfy { $0 == "-" }
}

private func cells(_ row: Substring) -> [Substring] {
    var result: [Substring] = []
    var from = row.startIndex
    var escaped = false
    for index in row.indices {
        if row[index] == "|", !escaped {
            result.append(row[from..<index])
            from = row.index(after: index)
        }
        escaped = row[index] == "\\" && !escaped
    }
    result.append(row[from...])
    // Outer pipes do not make cells.
    if result.count > 1, result[0].allSatisfy(\.isWhitespace) { result.removeFirst() }
    if result.count > 1, result[result.count - 1].allSatisfy(\.isWhitespace) { result.removeLast() }
    return result
}

private func closeCell(_ line: String) -> String {
    var cut = line.startIndex
    var escaped = false
    for index in line.indices {
        if line[index] == "|", !escaped { cut = line.index(after: index) }
        escaped = line[index] == "\\" && !escaped
    }
    return String(line[..<cut]) + closeInline(line[cut...])
}

// MARK: - Inline

/// A short run of digits, as in a citation label.
private func isCitationNumber(_ label: ArraySlice<Character>) -> Bool {
    (1...4).contains(label.count) && label.allSatisfy { $0.isASCII && $0.isNumber }
}

private struct Opener {
    let marker: Character
    let position: Int
    var length: Int
}

/// Closes or removes whatever is left open at the end of one run of inline text.
private func closeInline(_ input: Substring) -> String {
    var text = Array(input)
    while text.last?.isWhitespace == true { text.removeLast() }
    var openers: [Opener] = []
    // Open markers by kind, so a closer with nothing to match never searches the stack.
    var open: [Character: Int] = [:]
    var brackets: [Int] = []
    var removed = Set<Int>()
    var codeClose = ""
    var i = 0

    func runLength(_ from: Int) -> Int {
        var j = from
        while j < text.count, text[j] == text[from] { j += 1 }
        return j - from
    }

    while i < text.count {
        let c = text[i]
        switch c {
        case "\\":
            if i == text.count - 1 { removed.insert(i) }
            i += 2
        case "`":
            let length = runLength(i)
            var j = i + length
            var close: Int?
            var trailing = 0
            while j < text.count {
                if text[j] == "`" {
                    let other = runLength(j)
                    if other == length {
                        close = j + other
                        break
                    }
                    if j + other == text.count, other < length { trailing = other }
                    j += other
                } else {
                    j += 1
                }
            }
            if let close {
                i = close
            } else {
                if i + length >= text.count {
                    removed.formUnion(i..<text.count)
                } else {
                    codeClose = String(repeating: "`", count: length - trailing)
                }
                i = text.count
            }
        case "[":
            brackets.append(i)
            i += 1
        case "]":
            guard let bracket = brackets.popLast() else {
                i += 1
                continue
            }
            let image = bracket > 0 && text[bracket - 1] == "!"
            if i + 1 < text.count, text[i + 1] == "(" {
                var depth = 0
                var j = i + 1
                while j < text.count {
                    if text[j] == "(" {
                        depth += 1
                    } else if text[j] == ")" {
                        depth -= 1
                        if depth == 0 { break }
                    }
                    j += 1
                }
                if j < text.count {
                    i = j + 1
                } else {
                    // Half a link shows its label alone. A half citation shows nothing.
                    let target = String(text[(i + 2)...])
                    let citation = target.hasPrefix("aiux-cite:")
                        || (target.hasPrefix("aiux") && "aiux-cite:".hasPrefix(target))
                    removed.insert(bracket)
                    if image { removed.insert(bracket - 1) }
                    text.removeSubrange((citation ? bracket : i)...)
                    i = text.count
                }
            } else if i == text.count - 1, isCitationNumber(text[(bracket + 1)..<i]) {
                // A trailing "[1]" is most likely a citation still arriving.
                removed.formUnion(bracket...i)
                i += 1
            } else {
                // "[label]" at the very end is most likely a link still arriving.
                let before = image ? bracket - 2 : bracket - 1
                if i == text.count - 1, before < 0 || text[before].isWhitespace || text[before] == "(" {
                    removed.insert(bracket)
                    removed.insert(i)
                    if image { removed.insert(bracket - 1) }
                }
                i += 1
            }
        case "*", "_", "~":
            let length = runLength(i)
            let end = i + length
            let atEnd = end == text.count
            let previous: Character = i > 0 ? text[i - 1] : " "
            let next: Character = atEnd ? " " : text[end]
            func alphanumeric(_ c: Character) -> Bool { c.isLetter || c.isNumber }
            let canClose = !previous.isWhitespace && (c != "_" || !alphanumeric(next))
                && (c != "~" || length == 2 || atEnd)
            let canOpen = !next.isWhitespace && !alphanumeric(previous) && (c != "~" || length == 2)
            var remaining = length
            if canClose {
                while remaining > 0, open[c, default: 0] > 0,
                      let match = openers.lastIndex(where: { $0.marker == c }) {
                    while openers.count > match + 1 { open[openers.removeLast().marker, default: 0] -= 1 }
                    let used = min(openers[match].length, remaining)
                    openers[match].length -= used
                    remaining -= used
                    if openers[match].length == 0 { open[openers.remove(at: match).marker, default: 0] -= 1 }
                }
            }
            if remaining > 0 {
                if canOpen {
                    openers.append(Opener(marker: c, position: end - remaining, length: remaining))
                    open[c, default: 0] += 1
                } else if atEnd, remaining == length {
                    removed.formUnion(i..<end)
                }
            }
            i = end
        default:
            i += 1
        }
    }
    // Brackets that never closed.
    for bracket in brackets where bracket < text.count {
        removed.insert(bracket)
        if isCitationNumber(text[(bracket + 1)...]) { removed.formUnion((bracket + 1)..<text.count) }
        if bracket > 0, text[bracket - 1] == "!" { removed.insert(bracket - 1) }
    }

    var content = text.count - 1
    func skipEmpty() {
        while content >= 0, removed.contains(content) || content >= text.count || text[content].isWhitespace {
            content -= 1
        }
    }
    skipEmpty()
    var closers = codeClose
    for opener in openers.reversed() where opener.position < text.count {
        let after = opener.position + opener.length
        if content < after {
            removed.formUnion(opener.position..<after)
            skipEmpty()
        } else {
            closers += String(repeating: opener.marker, count: opener.length)
        }
    }
    var kept = String(text.indices.lazy.filter { !removed.contains($0) }.map { text[$0] })
    // A closing marker must not follow a space, except inside code.
    if codeClose.isEmpty {
        while kept.last?.isWhitespace == true { kept.removeLast() }
    }
    return kept + closers
}
