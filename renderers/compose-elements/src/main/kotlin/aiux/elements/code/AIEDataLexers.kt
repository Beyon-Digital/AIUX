package aiux.elements.code

import aiux.elements.code.AIETokenKind.Comment
import aiux.elements.code.AIETokenKind.Function
import aiux.elements.code.AIETokenKind.Keyword
import aiux.elements.code.AIETokenKind.Number
import aiux.elements.code.AIETokenKind.Plain
import aiux.elements.code.AIETokenKind.Type

// json, yaml, diff, bash and ansi.

internal fun lexJson(s: String, out: TokenSink) {
    val n = s.length
    var i = 0
    fun emit(end: Int, kind: AIETokenKind) {
        val stop = minOf(end, n)
        out.add(s, i, stop, kind)
        i = stop
    }
    while (i < n) {
        val c = s[i]
        val next = if (i + 1 < n) s[i + 1] else '\u0000'
        when {
            c == '"' -> {
                val end = quotedEnd(s, i)
                var after = end
                while (after < n && s[after].isWhitespace()) after++
                emit(end, if (after < n && s[after] == ':') Function else AIETokenKind.String)
            }
            c == '/' && next == '/' -> emit(lineEnd(s, i), Comment)
            c == '/' && next == '*' -> {
                val at = s.indexOf("*/", i + 2)
                emit(if (at < 0) n else at + 2, Comment)
            }
            c.isAsciiDigit() || (c == '-' && next.isAsciiDigit()) -> {
                var j = i + 1
                while (j < n && (s[j].isAsciiDigit() || s[j] in ".eE+-")) j++
                emit(j, Number)
            }
            c.isLetter() -> {
                var j = i + 1
                while (j < n && s[j].isLetterOrDigit()) j++
                val word = s.substring(i, j)
                emit(j, if (word == "true" || word == "false" || word == "null") Keyword else Plain)
            }
            else -> emit(i + 1, Plain)
        }
    }
}

private val YAML_CONSTANTS = setOf("true", "false", "null", "yes", "no", "on", "off", "~")
private val YAML_NUMBER = Regex("[-+]?(0x[0-9a-fA-F]+|[0-9]+(\\.[0-9]+)?([eE][-+]?[0-9]+)?)")

internal fun lexYaml(s: String, out: TokenSink) {
    val n = s.length
    var quote: Char? = null
    var blockIndent = -1
    var flow = 0
    var start = 0

    /** End of a quoted scalar body from [from] within the line, or -1 when it stays open. */
    fun closing(from: Int, end: Int, q: Char): Int {
        var j = from
        while (j < end) {
            if (q == '"' && s[j] == '\\') {
                j += 2
            } else if (s[j] == q) {
                if (q == '\'' && j + 1 < end && s[j + 1] == '\'') j += 2 else return j + 1
            } else {
                j++
            }
        }
        return -1
    }

    while (start <= n) {
        val end = lineEnd(s, start)
        var i = start
        fun emit(to: Int, kind: AIETokenKind) {
            val stop = minOf(to, end)
            out.add(s, i, stop, kind)
            i = stop
        }
        fun separates(at: Int): Boolean =
            at < end && s[at] == ':' && (at + 1 >= end || s[at + 1] == ' ' || s[at + 1] == '\t' || (flow > 0 && s[at + 1] in ",]}"))

        val open = quote
        if (open != null) {
            val close = closing(i, end, open)
            if (close < 0) {
                emit(end, AIETokenKind.String)
            } else {
                emit(close, AIETokenKind.String)
                quote = null
            }
        }
        val first = skipBlanks(s, start, end)
        val indent = first - start
        if (blockIndent >= 0 && i == start) {
            if (first == end || indent > blockIndent) emit(end, AIETokenKind.String) else blockIndent = -1
        }
        if (i == start && indent == 0 && end - start >= 3 &&
            (s.startsWith("---", start) || s.startsWith("...", start)) &&
            (end - start == 3 || s[start + 3] == ' ')
        ) {
            emit(start + 3, Keyword)
        }
        while (i < end) {
            val c = s[i]
            val next = if (i + 1 < end) s[i + 1] else ' '
            when {
                c == ' ' || c == '\t' -> emit(i + 1, Plain)
                c == '#' && (i == start || s[i - 1] == ' ' || s[i - 1] == '\t') -> emit(end, Comment)
                c == '"' || c == '\'' -> {
                    val close = closing(i + 1, end, c)
                    if (close < 0) {
                        quote = c
                        emit(end, AIETokenKind.String)
                    } else {
                        val key = separates(skipBlanks(s, close, end))
                        emit(close, if (key) Function else AIETokenKind.String)
                    }
                }
                (c == '-' || c == '?') && next == ' ' -> emit(i + 1, Plain)
                c == '[' || c == '{' -> {
                    flow++
                    emit(i + 1, Plain)
                }
                (c == ']' || c == '}') && flow > 0 -> {
                    flow--
                    emit(i + 1, Plain)
                }
                c == ',' || c == ':' && (next == ' ' || next == '\t' || flow > 0) -> emit(i + 1, Plain)
                c == '&' || c == '*' || c == '!' -> {
                    var j = i + 1
                    while (j < end && !s[j].isWhitespace() && s[j] !in ",[]{}") j++
                    emit(j, Type)
                }
                c == '|' || c == '>' -> {
                    var j = i + 1
                    while (j < end && (s[j] == '+' || s[j] == '-' || s[j].isAsciiDigit())) j++
                    val rest = skipBlanks(s, j, end)
                    if (rest == end || s[rest] == '#') blockIndent = scalarParentIndent(s, first, i) - start
                    emit(j, Plain)
                }
                else -> {
                    var j = i
                    while (j < end) {
                        if (separates(j)) break
                        if (s[j] == '#' && j > i && (s[j - 1] == ' ' || s[j - 1] == '\t')) break
                        if (flow > 0 && s[j] in ",[]{}") break
                        j++
                    }
                    val key = separates(j)
                    while (j > i + 1 && (s[j - 1] == ' ' || s[j - 1] == '\t')) j--
                    // Always advance, so a lone ":" cannot loop.
                    j = maxOf(j, i + 1)
                    val word = s.substring(i, j)
                    val kind = when {
                        key -> Function
                        word.lowercase() in YAML_CONSTANTS -> Keyword
                        word.length <= 64 && YAML_NUMBER.matches(word) -> Number
                        else -> Plain
                    }
                    emit(j, kind)
                }
            }
        }
        if (end >= n) break
        out.newLine()
        start = end + 1
    }
}

/** Position of the key owning a block scalar at [indicator]: leading "- " markers do not count. */
private fun scalarParentIndent(s: String, first: Int, indicator: Int): Int {
    var at = first
    while (at < indicator && s[at] == '-' && s[at + 1] == ' ') {
        val next = skipBlanks(s, at + 1, indicator)
        if (next == indicator) break
        at = next
    }
    return at
}

private val DIFF_HEADERS = listOf("diff ", "index ", "new file", "deleted file", "rename ", "similarity ")

internal fun lexDiff(s: String, out: TokenSink) {
    val n = s.length
    var start = 0
    var previousOldHeader = false
    while (start <= n) {
        val end = lineEnd(s, start)
        val oldHeader = s.startsWith("--- ", start) && s.startsWith("+++ ", end + 1)
        val newHeader = previousOldHeader && s.startsWith("+++ ", start)
        val kind = when {
            oldHeader || newHeader || DIFF_HEADERS.any { s.startsWith(it, start) } -> Comment
            s.startsWith("@@", start) -> Function
            s.startsWith("+", start) -> AIETokenKind.String
            s.startsWith("-", start) -> Keyword
            else -> Plain
        }
        previousOldHeader = oldHeader
        out.add(s, start, end, kind)
        if (end >= n) break
        out.newLine()
        start = end + 1
    }
}

private val BASH_KEYWORDS = setOf(
    "case", "do", "done", "elif", "else", "esac", "export", "fi", "for", "function", "if", "in", "local",
    "readonly", "return", "select", "then", "time", "until", "while",
)

/** Keywords that are followed by another command. */
private val BASH_COMMAND_PREFIXES = setOf("do", "elif", "else", "if", "then", "time", "until", "while")

private const val BASH_BREAKS = " \t\n;|&()<>\"'`$"

internal fun lexBash(s: String, out: TokenSink) {
    val n = s.length
    var i = 0
    var command = true
    val heredocs = ArrayDeque<String>()
    fun emit(end: Int, kind: AIETokenKind) {
        val stop = minOf(end, n)
        out.add(s, i, stop, kind)
        i = stop
    }
    fun isVariable(c: Char) = c.isLetterOrDigit() || c == '_'
    while (i < n) {
        val c = s[i]
        val next = if (i + 1 < n) s[i + 1] else '\u0000'
        when {
            c == '\n' -> {
                emit(i + 1, Plain)
                command = true
                while (heredocs.isNotEmpty() && i < n) {
                    val delimiter = heredocs.removeFirst()
                    while (i < n) {
                        val end = lineEnd(s, i)
                        val done = s.substring(i, end).trim() == delimiter
                        emit(end, AIETokenKind.String)
                        if (i < n && (!done || heredocs.isNotEmpty())) emit(i + 1, Plain)
                        if (done) break
                    }
                }
            }
            c == ' ' || c == '\t' -> emit(i + 1, Plain)
            c == '\\' -> emit(i + 2, Plain)
            c == '#' && (i == 0 || s[i - 1] in " \t\n;|&(") -> emit(lineEnd(s, i), Comment)
            c == '\'' -> {
                emit(quotedEnd(s, i, multiline = true, escapes = false), AIETokenKind.String)
                command = false
            }
            c == '"' || c == '`' -> {
                emit(quotedEnd(s, i, multiline = true), AIETokenKind.String)
                command = false
            }
            c == '$' && next == '\'' -> {
                emit(quotedEnd(s, i + 1, multiline = true), AIETokenKind.String)
                command = false
            }
            c == '$' && next == '{' -> {
                // Bounded, so many unclosed expansions stay linear.
                var j = i + 2
                while (j < n && j - i < 256 && s[j] != '}' && s[j] != '\n') j++
                if (j < n && s[j] == '}') emit(j + 1, Type) else emit(i + 2, Plain)
                command = false
            }
            c == '$' && next == '(' -> {
                emit(i + 2, Plain)
                command = true
            }
            c == '$' -> {
                var j = i + 1
                while (j < n && isVariable(s[j])) j++
                if (j == i + 1 && j < n && s[j] in "@*#?!$-") j++
                emit(j, if (j > i + 1) Type else Plain)
                command = false
            }
            c == '<' && next == '<' -> {
                if (i + 2 < n && s[i + 2] == '<') {
                    emit(i + 3, Plain)
                    continue
                }
                var j = i + 2
                if (j < n && (s[j] == '-' || s[j] == '~')) j++
                j = skipBlanks(s, j)
                val quote = if (j < n && (s[j] == '\'' || s[j] == '"')) s[j] else null
                if (quote != null) j++
                var k = j
                if (k < n && (s[k].isLetter() || s[k] == '_')) {
                    while (k < n && isVariable(s[k])) k++
                    heredocs.addLast(s.substring(j, k))
                    if (quote != null && k < n && s[k] == quote) k++
                    emit(j - if (quote != null) 1 else 0, Plain)
                    emit(k, AIETokenKind.String)
                } else {
                    emit(i + 2, Plain)
                }
            }
            c in ";|&()" -> {
                emit(i + 1, Plain)
                command = true
            }
            c == '<' || c == '>' -> emit(i + 1, Plain)
            else -> {
                var j = i + 1
                while (j < n && s[j] !in BASH_BREAKS && s[j] != '\\') j++
                val word = s.substring(i, j)
                val assignment = command && j > i + 1 && '=' in word && (c.isLetter() || c == '_')
                val kind = when {
                    assignment -> Plain
                    word in BASH_KEYWORDS && (command || word == "in" || word == "do") -> Keyword
                    word.all { it.isAsciiDigit() } -> Number
                    command && (c.isLetter() || c == '_' || c == '.' || c == '/') -> Function
                    else -> Plain
                }
                emit(j, kind)
                if (!assignment) command = word in BASH_COMMAND_PREFIXES && kind == Keyword
            }
        }
    }
}

private val ANSI_COLORS = listOf(
    AIEAnsiColor.Black, AIEAnsiColor.Red, AIEAnsiColor.Green, AIEAnsiColor.Yellow,
    AIEAnsiColor.Blue, AIEAnsiColor.Magenta, AIEAnsiColor.Cyan, AIEAnsiColor.White,
)

private fun ansiColor(index: Int): AIEAnsiColor? = when (index) {
    in 0..7 -> ANSI_COLORS[index]
    8 -> AIEAnsiColor.Gray
    in 9..15 -> ANSI_COLORS[index - 8]
    else -> null
}

/** Applies SGR colours and bold; every other escape sequence is removed. */
internal fun lexAnsi(s: String, out: TokenSink) {
    val n = s.length
    var i = 0
    var color: AIEAnsiColor? = null
    var bold = false
    var carriageReturn = false

    fun apply(parameters: String) {
        val codes = parameters.split(';').map { if (it.isEmpty()) 0 else it.toIntOrNull() ?: -1 }
        var k = 0
        while (k < codes.size) {
            when (val code = codes[k]) {
                0 -> {
                    color = null
                    bold = false
                }
                1 -> bold = true
                22 -> bold = false
                in 30..37 -> color = ansiColor(code - 30)
                39 -> color = null
                in 90..97 -> color = ansiColor(code - 90 + 8)
                38, 48 -> {
                    val mode = codes.getOrNull(k + 1)
                    if (code == 38) color = if (mode == 5) ansiColor(codes.getOrNull(k + 2) ?: -1) else null
                    k += if (mode == 5) 2 else if (mode == 2) 4 else 0
                }
            }
            k++
        }
    }

    while (i < n) {
        val c = s[i]
        if (c == '\u001B') {
            val next = if (i + 1 < n) s[i + 1] else '\u0000'
            when (next) {
                '[' -> {
                    var j = i + 2
                    while (j < n && s[j] in ' '..'?') j++
                    if (j < n && s[j] in '@'..'~') {
                        if (s[j] == 'm') apply(s.substring(i + 2, j))
                        j++
                    }
                    i = j
                }
                ']' -> {
                    var j = i + 2
                    while (j < n && s[j] != '\u0007' && s[j] != '\u001B' && s[j] != '\n') j++
                    if (j < n && s[j] == '\u0007') j++
                    if (j + 1 < n && s[j] == '\u001B' && s[j + 1] == '\\') j += 2
                    i = j
                }
                '\n' -> i++
                else -> i += 2
            }
            continue
        }
        when {
            c == '\r' -> {
                carriageReturn = true
                i++
            }
            c == '\n' -> {
                carriageReturn = false
                out.newLine()
                i++
            }
            c < ' ' && c != '\t' -> i++
            else -> {
                // Text after a lone carriage return overwrites the line.
                if (carriageReturn) {
                    out.clearLine()
                    carriageReturn = false
                }
                var j = i + 1
                while (j < n && (s[j] >= ' ' || s[j] == '\t')) j++
                out.add(s, i, j, Plain, color, bold)
                i = j
            }
        }
    }
}
