package aiux.elements.code

import aiux.elements.code.AIETokenKind.Comment
import aiux.elements.code.AIETokenKind.Function
import aiux.elements.code.AIETokenKind.Keyword
import aiux.elements.code.AIETokenKind.Number
import aiux.elements.code.AIETokenKind.Plain
import aiux.elements.code.AIETokenKind.Type

// html, css and markdown.

internal fun lexHtml(s: String, out: TokenSink) {
    val n = s.length
    var i = 0
    fun emit(end: Int, kind: AIETokenKind) {
        val stop = minOf(end, n)
        out.add(s, i, stop, kind)
        i = stop
    }
    fun after(pattern: String, from: Int): Int {
        val at = s.indexOf(pattern, from)
        return if (at < 0) n else at + pattern.length
    }
    while (i < n) {
        val c = s[i]
        when {
            s.startsWith("<!--", i) -> emit(after("-->", i + 4), Comment)
            s.startsWith("<!", i) || s.startsWith("<?", i) -> emit(after(">", i + 2), Keyword)
            c == '<' -> {
                val closing = i + 1 < n && s[i + 1] == '/'
                val nameStart = if (closing) i + 2 else i + 1
                if (nameStart >= n || !s[nameStart].isLetter()) {
                    emit(i + 1, Plain)
                    continue
                }
                var j = nameStart
                while (j < n && (s[j].isLetterOrDigit() || s[j] == '-' || s[j] == ':')) j++
                val name = s.substring(nameStart, j).lowercase()
                emit(nameStart, Plain)
                emit(j, Keyword)
                var value = false
                var selfClosing = false
                while (i < n && s[i] != '<') {
                    val a = s[i]
                    if (a == '>') {
                        emit(i + 1, Plain)
                        if (!closing && !selfClosing && (name == "script" || name == "style")) {
                            val end = s.indexOf("</$name", i, ignoreCase = true).let { if (it < 0) n else it }
                            val body = s.substring(i, end)
                            if (name == "style") lexCss(body, out) else lexCode(body, codeSpec("javascript")!!, out)
                            i = end
                        }
                        break
                    }
                    selfClosing = a == '/'
                    when {
                        a.isWhitespace() -> emit(i + 1, Plain)
                        a == '=' -> {
                            value = true
                            emit(i + 1, Plain)
                        }
                        a == '"' || a == '\'' -> {
                            emit(quotedEnd(s, i, multiline = true, escapes = false), AIETokenKind.String)
                            value = false
                        }
                        a == '/' && !value -> emit(i + 1, Plain)
                        else -> {
                            var k = i + 1
                            while (k < n && !s[k].isWhitespace() && s[k] != '>' && s[k] != '<' &&
                                (value || (s[k] != '=' && s[k] != '/' && s[k] != '"' && s[k] != '\''))
                            ) {
                                k++
                            }
                            emit(k, if (value) AIETokenKind.String else Function)
                            value = false
                        }
                    }
                }
            }
            c == '&' -> {
                var j = i + 1
                while (j < n && j - i < 32 && (s[j].isAsciiLetterOrDigit() || s[j] == '#')) j++
                if (j < n && s[j] == ';' && j > i + 1) emit(j + 1, Number) else emit(i + 1, Plain)
            }
            else -> {
                var j = i + 1
                while (j < n && s[j] != '<' && s[j] != '&') j++
                emit(j, Plain)
            }
        }
    }
}

/** At-rules whose block holds rules rather than declarations. */
private val NESTING_AT_RULES = setOf("media", "supports", "keyframes", "-webkit-keyframes", "layer", "container", "document")

internal fun lexCss(s: String, out: TokenSink) {
    val n = s.length
    var i = 0
    val blocks = ArrayList<Boolean>() // true when the block holds declarations
    var atRule: String? = null
    var inValue = false
    fun emit(end: Int, kind: AIETokenKind) {
        val stop = minOf(end, n)
        out.add(s, i, stop, kind)
        i = stop
    }
    fun isName(c: Char) = c.isLetterOrDigit() || c == '-' || c == '_'
    fun nameEnd(from: Int): Int {
        var j = from
        while (j < n && isName(s[j])) j++
        return j
    }
    while (i < n) {
        val c = s[i]
        val next = if (i + 1 < n) s[i + 1] else '\u0000'
        val declarations = blocks.lastOrNull() == true
        when {
            c.isWhitespace() -> emit(i + 1, Plain)
            c == '/' && next == '*' -> {
                val at = s.indexOf("*/", i + 2)
                emit(if (at < 0) n else at + 2, Comment)
            }
            c == '"' || c == '\'' -> emit(quotedEnd(s, i), AIETokenKind.String)
            c == '@' && (next.isLetter() || next == '-') -> {
                val end = nameEnd(i + 1)
                atRule = s.substring(i + 1, end).lowercase()
                emit(end, Keyword)
            }
            c == '{' -> {
                blocks.add(atRule !in NESTING_AT_RULES)
                atRule = null
                inValue = false
                emit(i + 1, Plain)
            }
            c == '}' || c == ';' -> {
                if (c == '}' && blocks.isNotEmpty()) blocks.removeAt(blocks.lastIndex)
                atRule = null
                inValue = false
                emit(i + 1, Plain)
            }
            c == ':' && declarations -> {
                inValue = true
                emit(i + 1, Plain)
            }
            c == '!' && next.isLetter() -> emit(nameEnd(i + 1), Keyword)
            c == '#' && isName(next) -> emit(nameEnd(i + 1), if (inValue) Number else Function)
            c.isAsciiDigit() || (c == '.' && next.isAsciiDigit()) ||
                ((c == '-' || c == '+') && (next.isAsciiDigit() || next == '.')) -> {
                var j = i + 1
                while (j < n && (s[j].isAsciiDigit() || s[j] == '.')) j++
                while (j < n && (s[j].isLetter() || s[j] == '%')) j++
                emit(j, Number)
            }
            c == '.' && !inValue && atRule == null && isName(next) -> emit(nameEnd(i + 1), Function)
            c == ':' && !inValue && atRule == null -> {
                var j = i + 1
                if (j < n && s[j] == ':') j++
                emit(nameEnd(j), Function)
            }
            isName(c) -> {
                val end = nameEnd(i)
                val after = skipBlanks(s, end)
                val following = if (after < n) s[after] else '\u0000'
                val kind = when {
                    following == '(' -> Function
                    inValue -> Plain
                    declarations -> if (following == ':') Keyword else Type
                    atRule != null -> Plain
                    else -> Type
                }
                emit(end, kind)
            }
            else -> emit(i + 1, Plain)
        }
    }
}

internal fun lexMarkdown(s: String, out: TokenSink) {
    val n = s.length
    val tick = Finder(s, "`")
    val stars = Finder(s, "**")
    val bracket = Finder(s, "]")
    val paren = Finder(s, ")")
    var fence: String? = null
    var start = 0
    while (start <= n) {
        val end = lineEnd(s, start)
        val first = skipBlanks(s, start, end)
        val open = fence
        if (open != null) {
            var j = first
            while (j < end && s[j] == open[0]) j++
            val closes = j - first >= open.length && skipBlanks(s, j, end) == end
            out.add(s, start, end, if (closes) Comment else AIETokenKind.String)
            if (closes) fence = null
        } else if (s.startsWith("```", first) || s.startsWith("~~~", first)) {
            var j = first
            while (j < end && s[j] == s[first]) j++
            fence = s.substring(first, j)
            out.add(s, start, end, Comment)
        } else {
            var hashes = first
            while (hashes < end && s[hashes] == '#') hashes++
            val level = hashes - first
            val c = if (first < end) s[first] else '\u0000'
            if (level in 1..6 && (hashes == end || s[hashes] == ' ')) {
                out.add(s, start, end, Keyword)
            } else if (c == '>') {
                out.add(s, start, end, Comment)
            } else if (isThematicBreak(s, first, end)) {
                out.add(s, start, end, Comment)
            } else {
                var i = start
                var marker = first
                if (c == '-' || c == '*' || c == '+') {
                    marker++
                } else {
                    while (marker < end && s[marker].isAsciiDigit()) marker++
                    if (marker > first && marker < end && (s[marker] == '.' || s[marker] == ')')) marker++ else marker = first
                }
                if (marker > first && marker < end && s[marker] == ' ') {
                    out.add(s, start, first, Plain)
                    out.add(s, first, marker, Number)
                    i = marker
                }
                var plain = i
                fun token(to: Int, kind: AIETokenKind) {
                    out.add(s, plain, i, Plain)
                    out.add(s, i, to, kind)
                    i = to
                    plain = to
                }
                while (i < end) {
                    if (s[i] == '`') {
                        val close = tick.next(i + 1, end)
                        if (close >= 0) {
                            token(close + 1, AIETokenKind.String)
                            continue
                        }
                    } else if (s.startsWith("**", i)) {
                        val close = stars.next(i + 2, end)
                        if (close >= 0) {
                            token(close + 2, Type)
                            continue
                        }
                    } else if (s[i] == '[') {
                        val close = bracket.next(i + 1, end)
                        if (close >= 0 && close + 1 < end && s[close + 1] == '(') {
                            val last = paren.next(close + 2, end)
                            if (last >= 0) {
                                token(close + 1, Function)
                                token(last + 1, AIETokenKind.String)
                                continue
                            }
                        }
                    }
                    i++
                }
                out.add(s, plain, end, Plain)
            }
        }
        if (end >= n) break
        out.newLine()
        start = end + 1
    }
}

private fun isThematicBreak(s: String, first: Int, end: Int): Boolean {
    if (first >= end) return false
    val c = s[first]
    if (c != '-' && c != '*' && c != '_') return false
    var count = 0
    for (i in first until end) {
        if (s[i] == c) count++ else if (s[i] != ' ' && s[i] != '\t') return false
    }
    return count >= 3
}
