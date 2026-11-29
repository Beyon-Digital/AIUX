package aiux.elements.code

// A small, linear-time lexer for the code block. No Android or Compose types, so the
// rules (and design/fixtures/highlight) can be mirrored by the Swift lexer.

enum class AIETokenKind { Keyword, String, Comment, Number, Function, Type, Plain }

/** SGR foreground colours from "ansi" input. Bright variants collapse, except bright black (Gray). */
enum class AIEAnsiColor { Black, Red, Green, Yellow, Blue, Magenta, Cyan, White, Gray }

/** A run of text with one style. [ansi] and [bold] are only set for "ansi" input. */
data class AIEToken(
    val text: String,
    val kind: AIETokenKind,
    val ansi: AIEAnsiColor? = null,
    val bold: Boolean = false,
)

/**
 * Splits [code] into lines (on "\n") of tokens. Adjacent tokens with the same style are merged and
 * an empty line is an empty list. Unknown languages are plain text. Never throws on unterminated
 * input. For every language except "ansi", joining the tokens gives back the input (CRLF as LF).
 */
fun aieHighlight(code: String, language: String?): List<List<AIEToken>> {
    val name = aieLanguage(language)
    val out = TokenSink()
    if (name == "ansi") {
        lexAnsi(code, out)
    } else {
        val source = code.replace("\r\n", "\n")
        when (name) {
            "bash" -> lexBash(source, out)
            "css" -> lexCss(source, out)
            "diff" -> lexDiff(source, out)
            "html" -> lexHtml(source, out)
            "json" -> lexJson(source, out)
            "markdown" -> lexMarkdown(source, out)
            "yaml" -> lexYaml(source, out)
            else -> {
                val spec = codeSpec(name)
                if (spec != null) lexCode(source, spec, out) else out.add(source, AIETokenKind.Plain)
            }
        }
    }
    return out.finish()
}

/** Canonical language name: lower case with aliases resolved. */
internal fun aieLanguage(language: String?): String {
    val name = language?.trim()?.lowercase().orEmpty()
    return when (name) {
        "ts" -> "typescript"
        "js" -> "javascript"
        "sh" -> "bash"
        "yml" -> "yaml"
        "kt" -> "kotlin"
        "py" -> "python"
        "rs" -> "rust"
        else -> name
    }
}

/** Collects tokens line by line. */
internal class TokenSink {
    private val lines = ArrayList<List<AIEToken>>()
    private var line = ArrayList<AIEToken>()
    private val buffer = StringBuilder()
    private var kind = AIETokenKind.Plain
    private var ansi: AIEAnsiColor? = null
    private var bold = false

    fun add(text: String, kind: AIETokenKind) = add(text, 0, text.length, kind)

    fun add(
        source: String,
        start: Int,
        end: Int,
        kind: AIETokenKind,
        ansi: AIEAnsiColor? = null,
        bold: Boolean = false,
    ) {
        var from = start
        for (i in start until end) {
            if (source[i] == '\n') {
                append(source, from, i, kind, ansi, bold)
                newLine()
                from = i + 1
            }
        }
        append(source, from, end, kind, ansi, bold)
    }

    private fun append(source: String, start: Int, end: Int, kind: AIETokenKind, ansi: AIEAnsiColor?, bold: Boolean) {
        if (end <= start) return
        if (kind != this.kind || ansi != this.ansi || bold != this.bold) flush()
        this.kind = kind
        this.ansi = ansi
        this.bold = bold
        buffer.append(source, start, end)
    }

    private fun flush() {
        if (buffer.isEmpty()) return
        line.add(AIEToken(buffer.toString(), kind, ansi, bold))
        buffer.setLength(0)
    }

    fun newLine() {
        flush()
        lines.add(line)
        line = ArrayList()
    }

    /** Drops the current line (a terminal carriage return). */
    fun clearLine() {
        buffer.setLength(0)
        line.clear()
    }

    fun finish(): List<List<AIEToken>> {
        newLine()
        return lines
    }
}

/**
 * Cached forward search for [pattern]. Callers must ask with non-decreasing positions, which keeps
 * repeated failed searches (many unmatched openers) linear overall.
 */
internal class Finder(private val source: String, private val pattern: String) {
    private var cached = -2

    /** Index of the next match at or after [from] that ends at or before [limit], else -1. */
    fun next(from: Int, limit: Int = source.length): Int {
        if (cached == -2 || (cached != -1 && cached < from)) cached = source.indexOf(pattern, from)
        return if (cached == -1 || cached + pattern.length > limit) -1 else cached
    }
}

/** End (exclusive) of a quoted string opening at [open]; unterminated runs to the line or text end. */
internal fun quotedEnd(
    s: String,
    open: Int,
    multiline: Boolean = false,
    escapes: Boolean = true,
): Int {
    val quote = s[open]
    var i = open + 1
    while (i < s.length) {
        val c = s[i]
        when {
            escapes && c == '\\' -> i += 2
            c == quote -> return i + 1
            c == '\n' && !multiline -> return i
            else -> i++
        }
    }
    return s.length
}

/** End (exclusive) of the line containing [from], not including the newline. */
internal fun lineEnd(s: String, from: Int): Int {
    val i = s.indexOf('\n', from)
    return if (i < 0) s.length else i
}

internal fun skipBlanks(s: String, from: Int, limit: Int = s.length): Int {
    var i = from
    while (i < limit && (s[i] == ' ' || s[i] == '\t')) i++
    return i
}
