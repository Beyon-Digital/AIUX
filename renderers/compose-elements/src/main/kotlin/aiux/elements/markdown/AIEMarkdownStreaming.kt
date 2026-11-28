package aiux.elements.markdown

// Pre-pass for streaming text: finish or hide syntax that has not fully arrived, so raw markers
// do not flash. One pass over the text; only the last inline context is rewritten.

private val QUOTE_PREFIX = Regex("^[ \t>]*")
private val LIST_MARKER = Regex("^(?:[-*+]|[0-9]{1,9}[.)])[ \t]+")
private val LONE_MARKER = Regex("(?:[-*+]|[0-9]{1,9}[.)]|#{1,6}|`{1,2}|~{1,2}|=+|--|\\*\\*|__|\\|)?")
private val PARTIAL_TASK = Regex("^([ \t>]*(?:[-*+]|[0-9]{1,9}[.)])[ \t]+)\\[[ xX]?$")
private val HEADING = Regex("^#{1,6}[ \t]")
private val BLOCK_PREFIX = Regex(
    "^[ \t>]*(?:(?:[-*+]|[0-9]{1,9}[.)])[ \t]+(?:\\[[ xX]\\][ \t]*)?|#{1,6}[ \t]+)?",
)
private val DELIMITER_CHARS = Regex("^[|: \t-]*$")
private val DELIMITER_CELL = Regex("^[ \t]*:?-+:?[ \t]*$")
private const val CITATION = "aiux-cite:"

private class Fence(val marker: Char, val length: Int, val line: Int, val quoted: Boolean)

private fun String.afterQuote(): String = substring(QUOTE_PREFIX.find(this)?.value?.length ?: 0)

internal fun aieCloseMarkdown(text: String): String {
    val lines = ArrayList(text.replace("\r\n", "\n").trimEnd().split('\n'))
    var fence: Fence? = null
    var lastFenceLine = -1
    for ((index, line) in lines.withIndex()) {
        val quoted = line.trimStart().startsWith(">")
        var open = fence
        if (open != null && open.quoted && !quoted) {
            fence = null
            open = null
        }
        var body = line.afterQuote()
        if (open == null) {
            body = body.substring(LIST_MARKER.find(body)?.value?.length ?: 0)
            val marker = body.firstOrNull()
            if (marker == '`' || marker == '~') {
                val length = body.takeWhile { it == marker }.length
                if (length >= 3 && (marker == '~' || body.indexOf('`', length) < 0)) {
                    fence = Fence(marker, length, index, quoted)
                    lastFenceLine = index
                }
            }
        } else {
            val length = body.takeWhile { it == open.marker }.length
            if (length >= open.length && body.substring(length).isBlank()) {
                fence = null
                lastFenceLine = index
            }
        }
    }

    val open = fence
    if (open != null) {
        // Code is shown as it arrives; only a half-typed closing fence is hidden.
        val tail = lines.last().afterQuote().trim()
        if (lines.lastIndex > open.line && tail.isNotEmpty() && tail.length < open.length &&
            tail.all { it == open.marker }
        ) {
            lines.removeAt(lines.lastIndex)
        }
        return lines.joinToString("\n")
    }

    // Hide markers that have no content yet.
    while (lines.isNotEmpty() && lines.lastIndex > lastFenceLine) {
        val line = lines.last()
        val task = PARTIAL_TASK.find(line)
        when {
            task != null -> lines[lines.lastIndex] = task.groupValues[1].trimEnd()
            LONE_MARKER.matches(line.afterQuote().trim()) -> lines.removeAt(lines.lastIndex)
            else -> break
        }
    }
    if (lines.isEmpty() || lines.lastIndex <= lastFenceLine) return lines.joinToString("\n")

    if (lines.last().afterQuote().startsWith("|")) return closeTable(lines, lastFenceLine)

    var start = lines.lastIndex
    while (start > lastFenceLine + 1 && !startsContext(lines[start - 1], lines[start])) start--
    val segment = lines.subList(start, lines.size).joinToString("\n")
    val first = lines[start]
    val indentedCode = first.startsWith("    ") && !LIST_MARKER.containsMatchIn(first.trimStart()) &&
        (start == 0 || lines[start - 1].isBlank())
    if (indentedCode || isThematicBreak(segment.trim())) return lines.joinToString("\n")

    val prefix = BLOCK_PREFIX.find(segment)?.value?.length ?: 0
    val closed = segment.substring(0, prefix) + closeInline(segment.substring(prefix))
    return (lines.subList(0, start) + closed).joinToString("\n")
}

private fun isThematicBreak(line: String): Boolean {
    val marker = line.firstOrNull() ?: return false
    return marker in "-*_" && line.count { it == marker } >= 3 &&
        line.all { it == marker || it == ' ' || it == '\t' }
}

/** Whether [line] begins its own inline context after [previous]. */
private fun startsContext(previous: String, line: String): Boolean {
    if (previous.isBlank() || line.isBlank()) return true
    val body = line.afterQuote()
    val before = previous.afterQuote()
    return before.isEmpty() || HEADING.containsMatchIn(before) || HEADING.containsMatchIn(body) ||
        LIST_MARKER.containsMatchIn(body) || body.startsWith("|") ||
        (line.trimStart().startsWith(">") && !previous.trimStart().startsWith(">"))
}

/** A table needs its delimiter row before it parses, so supply one while it is on the way. */
private fun closeTable(lines: MutableList<String>, lastFenceLine: Int): String {
    var start = lines.lastIndex
    while (start - 1 > lastFenceLine && lines[start - 1].afterQuote().startsWith("|")) start--
    val count = lines.size - start
    val delimiterPending = count == 2 && DELIMITER_CHARS.matches(lines.last().afterQuote())
    if (!delimiterPending) lines[lines.lastIndex] = closeCell(lines.last())
    if (count == 1 || delimiterPending) {
        var header = lines[start].trimEnd()
        if (!header.endsWith("|") || header.endsWith("\\|")) header = "$header |"
        lines[start] = header
        val prefix = header.substring(0, header.length - header.afterQuote().length)
        val columns = maxOf(cellsOf(header.afterQuote()).size, 1)
        val typed = if (delimiterPending) cellsOf(lines.last().afterQuote()) else emptyList()
        val complete = typed.size == columns && typed.all { DELIMITER_CELL.matches(it) }
        val delimiter = if (complete) lines.last() else prefix + "|" + "---|".repeat(columns)
        if (delimiterPending) lines[lines.lastIndex] = delimiter else lines.add(delimiter)
    }
    return lines.joinToString("\n")
}

private fun cellsOf(row: String): List<String> {
    val cells = ArrayList<String>()
    var from = 0
    var i = 0
    while (i < row.length) {
        if (row[i] == '\\') {
            i++
        } else if (row[i] == '|') {
            cells.add(row.substring(from, i))
            from = i + 1
        }
        i++
    }
    cells.add(row.substring(minOf(from, row.length)))
    // Outer pipes do not make cells.
    if (cells.size > 1 && cells.first().isBlank()) cells.removeAt(0)
    if (cells.size > 1 && cells.last().isBlank()) cells.removeAt(cells.lastIndex)
    return cells
}

private fun closeCell(line: String): String {
    var cut = line.lastIndexOf('|')
    while (cut > 0 && line[cut - 1] == '\\') cut = line.lastIndexOf('|', cut - 1)
    return line.substring(0, cut + 1) + closeInline(line.substring(cut + 1))
}

private class Opener(val marker: Char, val position: Int, var length: Int)

/** Closes or removes whatever is left open at the end of one run of inline text. */
private fun closeInline(input: String): String {
    var text = input.trimEnd()
    val openers = ArrayList<Opener>()
    // Open markers by kind, so a closer with nothing to match never searches the stack.
    val open = HashMap<Char, Int>()
    fun forget(opener: Opener) = open.merge(opener.marker, -1, Int::plus)
    val brackets = ArrayList<Int>()
    val removed = HashSet<Int>()
    var codeClose = ""
    var i = 0
    while (i < text.length) {
        when (val c = text[i]) {
            '\\' -> {
                if (i == text.length - 1) removed.add(i)
                i += 2
            }
            '`' -> {
                val length = runLength(text, i)
                var j = i + length
                var close = -1
                var trailing = 0
                while (j < text.length) {
                    if (text[j] == '`') {
                        val other = runLength(text, j)
                        if (other == length) {
                            close = j + other
                            break
                        }
                        if (j + other == text.length && other < length) trailing = other
                        j += other
                    } else {
                        j++
                    }
                }
                if (close >= 0) {
                    i = close
                } else {
                    if (i + length >= text.length) {
                        for (k in i until text.length) removed.add(k)
                    } else {
                        codeClose = "`".repeat(length - trailing)
                    }
                    i = text.length
                }
            }
            '[' -> {
                brackets.add(i)
                i++
            }
            ']' -> {
                val bracket = if (brackets.isEmpty()) -1 else brackets.removeAt(brackets.lastIndex)
                if (bracket < 0) {
                    i++
                    continue
                }
                val image = bracket > 0 && text[bracket - 1] == '!'
                if (i + 1 < text.length && text[i + 1] == '(') {
                    var depth = 0
                    var j = i + 1
                    while (j < text.length) {
                        if (text[j] == '(') depth++ else if (text[j] == ')' && --depth == 0) break
                        j++
                    }
                    if (j < text.length) {
                        i = j + 1
                    } else {
                        // Half a link: show the label alone. A half citation shows nothing.
                        val target = text.substring(i + 2)
                        val citation = target.startsWith(CITATION) ||
                            (target.startsWith("aiux") && CITATION.startsWith(target))
                        removed.add(bracket)
                        if (image) removed.add(bracket - 1)
                        text = if (citation) text.substring(0, bracket) else text.substring(0, i)
                        i = text.length
                    }
                } else if (i == text.length - 1 && isNumber(text, bracket + 1, i)) {
                    // A trailing "[1]" is most likely a citation still arriving.
                    for (k in bracket..i) removed.add(k)
                    i++
                } else {
                    // "[label]" at the very end is most likely a link still arriving.
                    val before = if (image) bracket - 2 else bracket - 1
                    if (i == text.length - 1 && (before < 0 || text[before].isWhitespace() || text[before] == '(')) {
                        removed.add(bracket)
                        removed.add(i)
                        if (image) removed.add(bracket - 1)
                    }
                    i++
                }
            }
            '*', '_', '~' -> {
                val length = runLength(text, i)
                val end = i + length
                val atEnd = end == text.length
                val previous = if (i > 0) text[i - 1] else ' '
                val next = if (atEnd) ' ' else text[end]
                val canClose = !previous.isWhitespace() &&
                    (c != '_' || !next.isLetterOrDigit()) && (c != '~' || length == 2 || atEnd)
                val canOpen = !next.isWhitespace() && !previous.isLetterOrDigit() && (c != '~' || length == 2)
                var remaining = length
                if (canClose) {
                    while (remaining > 0 && (open[c] ?: 0) > 0) {
                        val match = openers.indexOfLast { it.marker == c }
                        while (openers.lastIndex > match) forget(openers.removeAt(openers.lastIndex))
                        val opener = openers[match]
                        val used = minOf(opener.length, remaining)
                        opener.length -= used
                        remaining -= used
                        if (opener.length == 0) forget(openers.removeAt(match))
                    }
                }
                if (remaining > 0) {
                    if (canOpen) {
                        openers.add(Opener(c, end - remaining, remaining))
                        open.merge(c, 1, Int::plus)
                    } else if (atEnd && remaining == length) {
                        for (k in i until end) removed.add(k)
                    }
                }
                i = end
            }
            else -> i++
        }
    }
    // Brackets that never closed.
    for (bracket in brackets) {
        removed.add(bracket)
        if (isNumber(text, bracket + 1, text.length)) for (k in bracket + 1 until text.length) removed.add(k)
        if (bracket > 0 && text.getOrNull(bracket - 1) == '!') removed.add(bracket - 1)
    }

    var content = text.length - 1
    fun skipEmpty() {
        while (content >= 0 && (content in removed || content >= text.length || text[content].isWhitespace())) content--
    }
    skipEmpty()
    val closers = StringBuilder(codeClose)
    for (index in openers.indices.reversed()) {
        val opener = openers[index]
        val after = opener.position + opener.length
        if (opener.position >= text.length) continue
        if (content < after) {
            for (k in opener.position until after) removed.add(k)
            skipEmpty()
        } else {
            repeat(opener.length) { closers.append(opener.marker) }
        }
    }
    val kept = StringBuilder(text.length + closers.length)
    for (k in text.indices) if (k !in removed) kept.append(text[k])
    // A closing marker must not follow a space, except inside code.
    val body = if (codeClose.isEmpty()) kept.toString().trimEnd() else kept.toString()
    return body + closers
}

/** A short run of digits, as in a citation label. */
private fun isNumber(text: String, from: Int, to: Int): Boolean =
    to - from in 1..4 && (from until to).all { text[it] in '0'..'9' }

private fun runLength(text: String, from: Int): Int {
    var j = from
    while (j < text.length && text[j] == text[from]) j++
    return j - from
}
