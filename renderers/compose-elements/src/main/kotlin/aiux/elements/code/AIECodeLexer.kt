package aiux.elements.code

import aiux.elements.code.AIETokenKind.Comment
import aiux.elements.code.AIETokenKind.Function
import aiux.elements.code.AIETokenKind.Keyword
import aiux.elements.code.AIETokenKind.Number
import aiux.elements.code.AIETokenKind.Plain
import aiux.elements.code.AIETokenKind.Type

// One scanner for the programming languages: javascript, jsx, typescript, tsx, python, sql,
// kotlin, swift and rust.

internal class CodeSpec(
    val name: String,
    val keywords: Set<String>,
    val types: Set<String> = emptySet(),
    val lineComment: String = "//",
    val blockComments: Boolean = true,
    val nestedComments: Boolean = false,
    /** A capitalised identifier is a type. */
    val capitalTypes: Boolean = true,
) {
    val js = name == "javascript" || name == "jsx" || name == "typescript" || name == "tsx"
    val jsx = name == "jsx" || name == "tsx"
}

private fun words(list: String): Set<String> = list.split(' ').filter { it.isNotEmpty() }.toSet()

private const val JS_KEYWORDS =
    "async await break case catch class const continue debugger default delete do else export extends false " +
        "finally for from function get if import in instanceof let new null of return set static super switch " +
        "this throw true try typeof undefined var void while with yield"

private const val TS_KEYWORDS =
    "$JS_KEYWORDS abstract as asserts declare enum implements infer interface is keyof namespace private " +
        "protected public readonly satisfies type override"

private val TS_TYPES = words("any bigint boolean never number object string symbol unknown")

private val SPECS: Map<String, CodeSpec> = listOf(
    CodeSpec("javascript", words(JS_KEYWORDS)),
    CodeSpec("jsx", words(JS_KEYWORDS)),
    CodeSpec("typescript", words(TS_KEYWORDS), TS_TYPES),
    CodeSpec("tsx", words(TS_KEYWORDS), TS_TYPES),
    CodeSpec(
        "python",
        words(
            "False None True and as assert async await break case class continue def del elif else except " +
                "finally for from global if import in is lambda match nonlocal not or pass raise return try " +
                "while with yield",
        ),
        words("bool bytes dict float frozenset int list object set str tuple"),
        lineComment = "#",
        blockComments = false,
    ),
    CodeSpec(
        "sql",
        words(
            "add all alter and any as asc between by case check column constraint create cross database default " +
                "delete desc distinct drop else end exists false foreign from full group having if in index " +
                "inner insert into is join key left like limit not null offset on or order outer over partition " +
                "primary references returning right select set table then true union unique update using values " +
                "view when where with",
        ),
        words(
            "bigint blob boolean char date datetime decimal double float int integer json jsonb numeric real " +
                "serial smallint text time timestamp uuid varchar",
        ),
        lineComment = "--",
        capitalTypes = false,
    ),
    CodeSpec(
        "kotlin",
        words(
            "abstract actual annotation as break by catch class companion const constructor continue crossinline " +
                "data do else enum expect external false final finally for fun get if import in infix init " +
                "inline inner interface internal is lateinit noinline null object open operator out override " +
                "package private protected public reified return sealed set super suspend tailrec this throw " +
                "true try typealias val value var vararg when where while",
        ),
        nestedComments = true,
    ),
    CodeSpec(
        "swift",
        words(
            "Any Self actor as associatedtype async await break case catch class continue convenience default " +
                "defer deinit do else enum extension fallthrough false fileprivate final for func guard if " +
                "import in indirect init inout internal is lazy let mutating nil nonisolated open operator " +
                "override private protocol public repeat required rethrows return self some static struct " +
                "subscript super switch throw throws true try typealias unowned var weak where while",
        ),
        nestedComments = true,
    ),
    CodeSpec(
        "rust",
        words(
            "Self as async await break const continue crate dyn else enum extern false fn for if impl in let " +
                "loop match mod move mut pub ref return self static struct super trait true type unsafe use " +
                "where while",
        ),
        words("bool char f32 f64 i8 i16 i32 i64 i128 isize str u8 u16 u32 u64 u128 usize"),
        nestedComments = true,
    ),
).associateBy { it.name }

internal fun codeSpec(name: String): CodeSpec? = SPECS[name]

/** Keywords after which the next identifier names a function. */
private val DECLARES_FUNCTION = words("def fn fun func function")

/** Keywords after which "/" starts a regex and "<" starts a JSX element. */
private val BEFORE_EXPRESSION = words("await case default delete do else in of return throw typeof void yield")

private const val EXPRESSION_PUNCTUATION = "(,=:[!&|?{};+-*%<>~^"

private sealed class Frame {
    /** Ordinary code; [depth] counts open braces. */
    class Code(var depth: Int = 0) : Frame()

    /** Inside "<name ... >". */
    class Tag(val closing: Boolean) : Frame()

    /** Text between an opening and a closing JSX tag. */
    object Children : Frame()
}

internal fun lexCode(s: String, spec: CodeSpec, out: TokenSink) {
    CodeLexer(s, spec, out).run()
}

private class CodeLexer(private val s: String, private val spec: CodeSpec, private val out: TokenSink) {
    private val n = s.length
    private var i = 0
    private val stack = ArrayList<Frame>().apply { add(Frame.Code()) }

    /** Last significant character, and the last word if nothing but blanks followed it. */
    private var last: Char? = null
    private var lastWord: String? = null
    private var lineHasToken = false
    private var noRegexBefore = 0

    fun run() {
        while (i < n) {
            when (val frame = stack.last()) {
                is Frame.Code -> code(frame)
                is Frame.Tag -> tag(frame)
                Frame.Children -> children()
            }
        }
    }

    private fun emit(end: Int, kind: AIETokenKind) {
        val stop = minOf(end, n)
        out.add(s, i, stop, kind)
        i = stop
    }

    private fun significant(end: Int, kind: AIETokenKind, lastChar: Char, word: String? = null) {
        emit(end, kind)
        last = lastChar
        lastWord = word
        lineHasToken = true
    }

    private fun peek(offset: Int): Char = if (i + offset < n) s[i + offset] else '\u0000'

    private fun expressionPosition(): Boolean {
        val previous = last ?: return true
        val word = lastWord
        return if (word != null) word in BEFORE_EXPRESSION else previous in EXPRESSION_PUNCTUATION
    }

    private fun code(frame: Frame.Code) {
        val c = s[i]
        if (c.isWhitespace()) {
            if (c == '\n') lineHasToken = false
            emit(i + 1, Plain)
            return
        }
        if (s.startsWith(spec.lineComment, i)) {
            emit(lineEnd(s, i), Comment)
            return
        }
        if (spec.blockComments && c == '/' && peek(1) == '*') {
            emit(blockCommentEnd(), Comment)
            return
        }
        if (string()) return
        if (c.isAsciiDigit() || (c == '.' && peek(1).isAsciiDigit() && !(i > 0 && isIdentifierPart(s[i - 1])))) {
            significant(numberEnd(), Number, '0')
            return
        }
        if (isIdentifierStart(c)) {
            identifier()
            return
        }
        if (special(c)) return
        if (spec.jsx && c == '<' && openTag()) return
        if (c == '{') frame.depth++
        if (c == '}') {
            if (frame.depth > 0) {
                frame.depth--
            } else if (stack.size > 1) {
                stack.removeAt(stack.lastIndex)
            }
        }
        significant(i + 1, Plain, c)
    }

    private fun blockCommentEnd(): Int {
        var depth = 1
        var j = i + 2
        while (j < n) {
            if (s[j] == '*' && j + 1 < n && s[j + 1] == '/') {
                j += 2
                if (--depth == 0) return j
            } else if (spec.nestedComments && s[j] == '/' && j + 1 < n && s[j + 1] == '*') {
                j += 2
                depth++
            } else {
                j++
            }
        }
        return n
    }

    /** Consumes a string (or string-like literal) starting here, if there is one. */
    private fun string(): Boolean {
        val c = s[i]
        val end: Int = when (spec.name) {
            "python" -> pythonStringEnd()
            "sql" -> when (c) {
                '\'' -> sqlStringEnd()
                // Quoted identifiers are plain, so keywords inside them stay unmarked.
                '"', '`' -> {
                    significant(quotedEnd(s, i, escapes = false), Plain, c)
                    return true
                }
                else -> -1
            }
            "kotlin" -> when {
                s.startsWith("\"\"\"", i) -> delimitedEnd(i + 3, "\"\"\"", escapes = false)
                c == '"' || c == '\'' -> quotedEnd(s, i)
                else -> -1
            }
            "swift" -> when {
                s.startsWith("\"\"\"", i) -> delimitedEnd(i + 3, "\"\"\"", escapes = true)
                c == '"' -> quotedEnd(s, i)
                c == '#' -> return swiftHash()
                else -> -1
            }
            "rust" -> when {
                c == '\'' -> return rustQuote()
                c == '"' -> quotedEnd(s, i, multiline = true)
                c == 'r' || c == 'b' || c == 'c' -> rustPrefixedEnd()
                else -> -1
            }
            else -> when {
                c == '"' || c == '\'' -> quotedEnd(s, i)
                c == '`' -> quotedEnd(s, i, multiline = true)
                c == '/' && i >= noRegexBefore && expressionPosition() -> regexEnd()
                else -> -1
            }
        }
        if (end < 0) return false
        significant(end, AIETokenKind.String, '"')
        return true
    }

    private fun delimitedEnd(from: Int, delimiter: String, escapes: Boolean): Int {
        var j = from
        while (j < n) {
            if (escapes && s[j] == '\\') {
                j += 2
            } else if (s.startsWith(delimiter, j)) {
                return j + delimiter.length
            } else {
                j++
            }
        }
        return n
    }

    private fun pythonStringEnd(): Int {
        var j = i
        while (j < n && j - i < 2 && s[j] in "rRbBuUfF") j++
        if (j >= n || (s[j] != '"' && s[j] != '\'')) return -1
        val triple = if (s[j] == '"') "\"\"\"" else "'''"
        return if (s.startsWith(triple, j)) delimitedEnd(j + 3, triple, escapes = true) else quotedEnd(s, j)
    }

    private fun sqlStringEnd(): Int {
        var j = i + 1
        while (j < n) {
            if (s[j] == '\'') {
                if (j + 1 < n && s[j + 1] == '\'') j += 2 else return j + 1
            } else {
                j++
            }
        }
        return n
    }

    /** Closing quote followed by [hashes] "#" characters. */
    private fun rawEnd(from: Int, hashes: Int): Int {
        var quote = s.indexOf('"', from)
        while (quote >= 0) {
            var count = 0
            while (count < hashes && quote + 1 + count < n && s[quote + 1 + count] == '#') count++
            if (count == hashes) return quote + 1 + hashes
            quote = s.indexOf('"', quote + 1)
        }
        return n
    }

    private fun swiftHash(): Boolean {
        var j = i
        while (j < n && s[j] == '#') j++
        val hashes = j - i
        if (j < n && s[j] == '"') {
            significant(rawEnd(j + 1, hashes), AIETokenKind.String, '"')
        } else if (hashes == 1 && j < n && isIdentifierStart(s[j])) {
            while (j < n && isIdentifierPart(s[j])) j++
            significant(j, Keyword, 'a')
        } else {
            significant(j, Plain, '#')
        }
        return true
    }

    private fun rustPrefixedEnd(): Int {
        var j = i
        if (s[j] == 'b' || s[j] == 'c') j++
        if (j < n && s[j] == 'r') {
            var k = j + 1
            while (k < n && s[k] == '#') k++
            return if (k < n && s[k] == '"') rawEnd(k + 1, k - j - 1) else -1
        }
        return if (j > i && j < n && (s[j] == '"' || (s[i] == 'b' && s[j] == '\''))) {
            quotedEnd(s, j, multiline = s[j] == '"')
        } else {
            -1
        }
    }

    /** A character literal or a lifetime. */
    private fun rustQuote(): Boolean {
        val next = peek(1)
        val width = if (next.isHighSurrogate()) 2 else 1
        when {
            next == '\\' -> significant(quotedEnd(s, i), AIETokenKind.String, '"')
            peek(1 + width) == '\'' && next != '\n' -> significant(i + 2 + width, AIETokenKind.String, '"')
            isIdentifierStart(next) -> {
                var j = i + 1
                while (j < n && isIdentifierPart(s[j])) j++
                significant(j, Type, 'a')
            }
            else -> significant(i + 1, Plain, '\'')
        }
        return true
    }

    private fun regexEnd(): Int {
        var j = i + 1
        var inClass = false
        while (j < n && s[j] != '\n') {
            when (s[j]) {
                '\\' -> j++
                '[' -> inClass = true
                ']' -> inClass = false
                '/' -> if (!inClass) {
                    j++
                    while (j < n && s[j].isLetter()) j++
                    return j
                }
            }
            j++
        }
        noRegexBefore = j
        return -1
    }

    private fun numberEnd(): Int {
        var j = i
        if (s[j] == '0' && j + 1 < n && s[j + 1] in "xXbBoO") {
            j += 2
            while (j < n && (s[j].isAsciiLetterOrDigit() || s[j] == '_')) j++
            return j
        }
        fun digits() {
            while (j < n && (s[j].isAsciiDigit() || s[j] == '_')) j++
        }
        digits()
        if (j + 1 < n && s[j] == '.' && s[j + 1].isAsciiDigit()) {
            j++
            digits()
        }
        if (j + 1 < n && (s[j] == 'e' || s[j] == 'E')) {
            val sign = if (s[j + 1] == '+' || s[j + 1] == '-') 1 else 0
            if (j + 1 + sign < n && s[j + 1 + sign].isAsciiDigit()) {
                j += 1 + sign
                digits()
            }
        }
        // Suffixes such as 10L, 1.5f, 10n, 3u32.
        while (j < n && (s[j].isAsciiLetterOrDigit() || s[j] == '_')) j++
        return j
    }

    private fun isIdentifierStart(c: Char) = c.isLetter() || c == '_' || (c == '$' && spec.js)

    private fun isIdentifierPart(c: Char) = isIdentifierStart(c) || c.isDigit()

    private fun identifier() {
        var j = i + 1
        while (j < n && isIdentifierPart(s[j])) j++
        val word = s.substring(i, j)
        val next = skipBlanks(s, j)
        val nextChar = if (next < n) s[next] else '\u0000'
        val member = last == '.' && !(i >= 2 && s[i - 2] == '.')
        val objectKey = spec.js && nextChar == ':' && (last == '{' || last == ',')
        val key = if (spec.name == "sql") word.lowercase() else word
        val declared = lastWord in DECLARES_FUNCTION && nextChar != '.'
        val macro = spec.name == "rust" && j < n && s[j] == '!' && !(j + 1 < n && s[j + 1] == '=')
        val kind = when {
            macro -> Function
            key in spec.keywords && !member && !objectKey -> Keyword
            declared -> Function
            key in spec.types -> Type
            spec.capitalTypes && word[0].isUpperCase() &&
                (word.length == 1 || word.any { it.isLowerCase() }) -> Type
            nextChar == '(' -> Function
            else -> Plain
        }
        if (macro) j++
        significant(j, kind, 'a', if (kind == Keyword) key else null)
    }

    /** Annotations, attributes and decorators. */
    private fun special(c: Char): Boolean {
        if (c != '@' || !isIdentifierStart(peek(1))) return false
        val kind = when (spec.name) {
            "kotlin" -> Type
            "swift" -> Keyword
            "python" -> if (lineHasToken) return false else Function
            else -> return false
        }
        var j = i + 1
        while (j < n && (isIdentifierPart(s[j]) || s[j] == '.')) j++
        significant(j, kind, 'a')
        return true
    }

    // JSX

    private fun isTagNamePart(c: Char) = c.isLetterOrDigit() || c == '_' || c == '-' || c == '.' || c == ':' || c == '$'

    private fun openTag(): Boolean {
        val next = peek(1)
        if (!expressionPosition() || !(next.isLetter() || next == '>')) return false
        var j = i + 1
        while (j < n && isTagNamePart(s[j])) j++
        if (spec.name == "tsx") {
            // "<T,>(" and "<T extends X>(" are generics, not elements.
            var k = j
            while (k < n && s[k].isWhitespace()) k++
            if (k < n && (s[k] == ',' || (k > j && s.startsWith("extends ", k)))) return false
        }
        emitTagStart(i + 1, j, closing = false)
        return true
    }

    private fun emitTagStart(nameStart: Int, nameEnd: Int, closing: Boolean) {
        val name = s.substring(nameStart, nameEnd)
        emit(nameStart, Plain)
        emit(nameEnd, if (name.firstOrNull()?.isUpperCase() == true || '.' in name) Type else Keyword)
        stack.add(Frame.Tag(closing))
    }

    private fun tag(frame: Frame.Tag) {
        val c = s[i]
        when {
            c == '>' || (c == '/' && peek(1) == '>') -> {
                emit(if (c == '>') i + 1 else i + 2, Plain)
                stack.removeAt(stack.lastIndex)
                if (c == '>') {
                    if (!frame.closing) {
                        stack.add(Frame.Children)
                    } else if (stack.last() == Frame.Children) {
                        stack.removeAt(stack.lastIndex)
                    }
                }
                last = ')'
                lastWord = null
            }
            c == '{' -> {
                emit(i + 1, Plain)
                last = '{'
                lastWord = null
                stack.add(Frame.Code())
            }
            c == '"' || c == '\'' -> emit(quotedEnd(s, i, multiline = true, escapes = false), AIETokenKind.String)
            c == '/' && peek(1) == '*' -> emit(blockCommentEnd(), Comment)
            c.isLetter() || c == '_' -> {
                var j = i + 1
                while (j < n && isTagNamePart(s[j])) j++
                emit(j, Function)
            }
            else -> emit(i + 1, Plain)
        }
    }

    private fun children() {
        val c = s[i]
        val next = peek(1)
        when {
            c == '{' -> {
                emit(i + 1, Plain)
                last = '{'
                lastWord = null
                stack.add(Frame.Code())
            }
            c == '<' && (next == '/' || next == '>' || next.isLetter()) -> {
                val nameStart = if (next == '/') i + 2 else i + 1
                var j = nameStart
                while (j < n && isTagNamePart(s[j])) j++
                emitTagStart(nameStart, j, closing = next == '/')
            }
            else -> {
                var j = i + 1
                while (j < n && s[j] != '<' && s[j] != '{') j++
                emit(j, Plain)
            }
        }
    }
}

internal fun Char.isAsciiDigit() = this in '0'..'9'

internal fun Char.isAsciiLetterOrDigit() = this in '0'..'9' || this in 'a'..'z' || this in 'A'..'Z'
