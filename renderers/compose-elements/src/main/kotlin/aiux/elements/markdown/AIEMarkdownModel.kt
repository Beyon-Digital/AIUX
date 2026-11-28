package aiux.elements.markdown

import org.intellij.markdown.IElementType
import org.intellij.markdown.MarkdownElementTypes
import org.intellij.markdown.MarkdownTokenTypes
import org.intellij.markdown.ast.ASTNode
import org.intellij.markdown.flavours.gfm.GFMElementTypes
import org.intellij.markdown.flavours.gfm.GFMFlavourDescriptor
import org.intellij.markdown.flavours.gfm.GFMTokenTypes
import org.intellij.markdown.parser.MarkdownParser

// Markdown source to a small block model with no Compose types.

internal sealed interface MdBlock {
    data class Paragraph(val runs: List<MdRun>) : MdBlock
    data class Heading(val level: Int, val runs: List<MdRun>) : MdBlock
    data class Code(val code: String, val language: String?) : MdBlock
    data class Quote(val blocks: List<MdBlock>) : MdBlock
    data class Items(val ordered: Boolean, val start: Int, val items: List<MdItem>) : MdBlock
    data class Table(
        val header: List<List<MdRun>>,
        val rows: List<List<List<MdRun>>>,
        val alignments: List<MdAlign>,
    ) : MdBlock

    data object Rule : MdBlock
}

/** [checked] is null for items that are not tasks. */
internal data class MdItem(val checked: Boolean?, val blocks: List<MdBlock>)

internal enum class MdAlign { Start, Center, End }

internal data class MdRun(
    val text: String,
    val bold: Boolean = false,
    val italic: Boolean = false,
    val strike: Boolean = false,
    val code: Boolean = false,
    val link: MdLink? = null,
)

/** [id] separates neighbouring links; [citation] is set for `aiux-cite:<id>` links. */
internal data class MdLink(val url: String, val id: Int, val citation: String? = null)

private const val CITATION_SCHEME = "aiux-cite:"
private val SAFE_SCHEMES = listOf("http:", "https:", "mailto:", CITATION_SCHEME)

/** The URL if it may be tapped (http, https, mailto, aiux-cite), else null. */
internal fun aieSafeUrl(url: String): String? {
    val trimmed = url.trim()
    if (trimmed.any { it.isWhitespace() || it.isISOControl() }) return null
    val scheme = SAFE_SCHEMES.firstOrNull { trimmed.startsWith(it, ignoreCase = true) } ?: return null
    return if (trimmed.length > scheme.length) trimmed else null
}

/** Containers nested deeper than this are shown as source text. */
private const val MAX_DEPTH = 24

internal fun aieParseMarkdown(text: String): List<MdBlock> {
    val source = text.replace("\r\n", "\n")
    fun plain() = listOf(MdBlock.Paragraph(listOf(MdRun(source))))
    return try {
        val root = MarkdownParser(GFMFlavourDescriptor()).buildMarkdownTreeFromString(source)
        MarkdownReader(source, root).blocks(root, 0)
    } catch (_: Exception) {
        plain()
    } catch (_: StackOverflowError) {
        plain()
    }
}

private val HEADINGS: Map<IElementType, Int> = mapOf(
    MarkdownElementTypes.ATX_1 to 1,
    MarkdownElementTypes.ATX_2 to 2,
    MarkdownElementTypes.ATX_3 to 3,
    MarkdownElementTypes.ATX_4 to 4,
    MarkdownElementTypes.ATX_5 to 5,
    MarkdownElementTypes.ATX_6 to 6,
    MarkdownElementTypes.SETEXT_1 to 1,
    MarkdownElementTypes.SETEXT_2 to 2,
)

private val LINE_BREAK_TAG = Regex("<br[ \t]*/?>", RegexOption.IGNORE_CASE)

private class MarkdownReader(private val source: String, root: ASTNode) {
    private val definitions = HashMap<String, String>()
    private var links = 0

    init {
        val pending = ArrayList<ASTNode>()
        pending.add(root)
        while (pending.isNotEmpty()) {
            val node = pending.removeAt(pending.lastIndex)
            if (node.type == MarkdownElementTypes.LINK_DEFINITION) {
                val label = node.child(MarkdownElementTypes.LINK_LABEL)
                val destination = node.child(MarkdownElementTypes.LINK_DESTINATION)
                if (label != null && destination != null) {
                    definitions.getOrPut(normalizeLabel(text(label))) { text(destination) }
                }
            } else {
                // Reversed, so the first definition of a label wins.
                for (i in node.children.indices.reversed()) pending.add(node.children[i])
            }
        }
    }

    private fun text(node: ASTNode) = source.substring(node.startOffset, node.endOffset)

    private fun ASTNode.child(type: IElementType) = children.firstOrNull { it.type == type }

    private fun normalizeLabel(label: String) = label.lowercase().split(Regex("\\s+")).joinToString(" ")

    fun blocks(parent: ASTNode, depth: Int): List<MdBlock> {
        val result = ArrayList<MdBlock>()
        for (node in parent.children) block(node, depth, result)
        return result
    }

    private fun block(node: ASTNode, depth: Int, into: MutableList<MdBlock>) {
        if (depth > MAX_DEPTH) {
            into.add(MdBlock.Paragraph(listOf(MdRun(text(node)))))
            return
        }
        val level = HEADINGS[node.type]
        when {
            level != null -> {
                val content = node.child(MarkdownTokenTypes.ATX_CONTENT)
                    ?: node.child(MarkdownTokenTypes.SETEXT_CONTENT)
                into.add(MdBlock.Heading(level, content?.let { inline(it) }.orEmpty()))
            }
            node.type == MarkdownElementTypes.PARAGRAPH -> {
                val runs = inline(node)
                if (runs.isNotEmpty()) into.add(MdBlock.Paragraph(runs))
            }
            node.type == MarkdownElementTypes.CODE_FENCE -> into.add(fence(node))
            node.type == MarkdownElementTypes.CODE_BLOCK -> into.add(indentedCode(node))
            node.type == MarkdownElementTypes.BLOCK_QUOTE -> into.add(MdBlock.Quote(blocks(node, depth + 1)))
            node.type == MarkdownElementTypes.UNORDERED_LIST -> into.add(list(node, false, depth))
            node.type == MarkdownElementTypes.ORDERED_LIST -> into.add(list(node, true, depth))
            node.type == MarkdownTokenTypes.HORIZONTAL_RULE -> into.add(MdBlock.Rule)
            node.type == GFMElementTypes.TABLE -> into.add(table(node))
            // Raw HTML is never interpreted; it is shown as text.
            node.type == MarkdownElementTypes.HTML_BLOCK ->
                into.add(MdBlock.Paragraph(listOf(MdRun(text(node).trim()))))
            node.type == MarkdownElementTypes.LINK_DEFINITION -> Unit
            else -> for (child in node.children) block(child, depth + 1, into)
        }
    }

    private fun fence(node: ASTNode): MdBlock.Code {
        var language: String? = null
        val code = StringBuilder()
        var body = false
        for (child in node.children) {
            when (child.type) {
                MarkdownTokenTypes.FENCE_LANG ->
                    language = text(child).trim().substringBefore(' ').ifEmpty { null }
                MarkdownTokenTypes.CODE_FENCE_CONTENT -> code.append(text(child))
                // The first newline ends the opening fence.
                MarkdownTokenTypes.EOL -> if (body) code.append('\n') else body = true
                else -> Unit
            }
        }
        return MdBlock.Code(code.toString().removeSuffix("\n"), language)
    }

    private fun indentedCode(node: ASTNode): MdBlock.Code {
        val code = StringBuilder()
        for (child in node.children) {
            when (child.type) {
                MarkdownTokenTypes.CODE_LINE -> {
                    val line = text(child)
                    var indent = 0
                    while (indent < 4 && indent < line.length && line[indent] == ' ') indent++
                    code.append(line, indent, line.length)
                }
                MarkdownTokenTypes.EOL -> code.append('\n')
                else -> Unit
            }
        }
        return MdBlock.Code(code.toString().trimEnd('\n'), null)
    }

    private fun list(node: ASTNode, ordered: Boolean, depth: Int): MdBlock.Items {
        val items = node.children.filter { it.type == MarkdownElementTypes.LIST_ITEM }
        val start = items.firstOrNull()?.child(MarkdownTokenTypes.LIST_NUMBER)
            ?.let { number -> text(number).trim().takeWhile { it.isDigit() }.toIntOrNull() } ?: 1
        return MdBlock.Items(
            ordered,
            start,
            items.map { item ->
                val box = item.child(GFMTokenTypes.CHECK_BOX)
                MdItem(box?.let { text(it).contains('x', ignoreCase = true) }, blocks(item, depth + 1))
            },
        )
    }

    private fun table(node: ASTNode): MdBlock.Table {
        fun cells(row: ASTNode) =
            row.children.filter { it.type == GFMTokenTypes.CELL }.map { inline(it, inTable = true) }
        val header = node.child(GFMElementTypes.HEADER)?.let { cells(it) }.orEmpty()
        val rows = node.children.filter { it.type == GFMElementTypes.ROW }.map { row ->
            val values = cells(row)
            List(header.size) { values.getOrNull(it).orEmpty() }
        }
        val delimiter = node.child(GFMTokenTypes.TABLE_SEPARATOR)
            ?.let { text(it).trim().removePrefix("|").removeSuffix("|").split('|') }
            .orEmpty()
        val alignments = List(header.size) { column ->
            val spec = delimiter.getOrNull(column)?.trim().orEmpty()
            when {
                spec.endsWith(':') -> if (spec.startsWith(':')) MdAlign.Center else MdAlign.End
                else -> MdAlign.Start
            }
        }
        return MdBlock.Table(header, rows, alignments)
    }

    private fun inline(node: ASTNode, inTable: Boolean = false): List<MdRun> {
        val builder = RunBuilder(inTable)
        builder.children(node.children, MdRun(""))
        return builder.finish()
    }

    /** Turns inline nodes into styled runs. A run with empty text stands for the current style. */
    private inner class RunBuilder(private val inTable: Boolean) {
        private val runs = ArrayList<MdRun>()
        private val pending = StringBuilder()
        private var style = MdRun("")

        /** True at the start of a line, where indentation and quote markers are dropped. */
        private var lineStart = false

        private fun append(value: String, next: MdRun) {
            if (next != style) flush()
            style = next
            pending.append(value)
        }

        private fun flush() {
            if (pending.isEmpty()) return
            val value = if (style.code) pending.toString() else decode(pending.toString())
            pending.setLength(0)
            runs.add(style.copy(text = value))
        }

        fun finish(): List<MdRun> {
            flush()
            while (runs.isNotEmpty()) {
                val first = runs.first()
                val trimmed = first.text.trimStart()
                if (trimmed.isEmpty()) runs.removeAt(0) else {
                    runs[0] = first.copy(text = trimmed)
                    break
                }
            }
            while (runs.isNotEmpty()) {
                val last = runs.last()
                val trimmed = last.text.trimEnd()
                if (trimmed.isEmpty()) runs.removeAt(runs.lastIndex) else {
                    runs[runs.lastIndex] = last.copy(text = trimmed)
                    break
                }
            }
            return runs
        }

        fun children(nodes: List<ASTNode>, current: MdRun) {
            for (i in nodes.indices) {
                val node = nodes[i]
                // "<a@b.com>" keeps its angle brackets as siblings.
                if (node.type == MarkdownTokenTypes.LT &&
                    nodes.getOrNull(i + 1)?.type == MarkdownTokenTypes.EMAIL_AUTOLINK
                ) {
                    continue
                }
                if (node.type == MarkdownTokenTypes.GT &&
                    nodes.getOrNull(i - 1)?.type == MarkdownTokenTypes.EMAIL_AUTOLINK
                ) {
                    continue
                }
                node(node, current)
            }
        }

        private fun node(node: ASTNode, current: MdRun) {
            val type = node.type
            if (lineStart && (type == MarkdownTokenTypes.WHITE_SPACE || type == MarkdownTokenTypes.BLOCK_QUOTE)) return
            val afterBreak = lineStart
            lineStart = false
            when (type) {
                MarkdownTokenTypes.EOL -> {
                    if (!afterBreak) {
                        while (pending.endsWith(" ")) pending.setLength(pending.length - 1)
                        append(" ", current)
                    }
                    lineStart = true
                }
                MarkdownTokenTypes.HARD_LINE_BREAK -> {
                    append("\n", current)
                    // The following newline adds nothing.
                    lineStart = true
                }
                MarkdownElementTypes.EMPH ->
                    children(node.inside(MarkdownTokenTypes.EMPH, 1), current.copy(italic = true))
                MarkdownElementTypes.STRONG ->
                    children(node.inside(MarkdownTokenTypes.EMPH, 2), current.copy(bold = true))
                GFMElementTypes.STRIKETHROUGH ->
                    children(node.inside(GFMTokenTypes.TILDE, 2), current.copy(strike = true))
                MarkdownElementTypes.CODE_SPAN -> codeSpan(node, current)
                MarkdownElementTypes.INLINE_LINK -> {
                    val label = node.child(MarkdownElementTypes.LINK_TEXT)
                    val destination = node.child(MarkdownElementTypes.LINK_DESTINATION)
                        ?.let { text(it).removeSurrounding("<", ">") }.orEmpty()
                    link(destination, label.brackets(), current)
                }
                MarkdownElementTypes.FULL_REFERENCE_LINK, MarkdownElementTypes.SHORT_REFERENCE_LINK -> {
                    val label = node.child(MarkdownElementTypes.LINK_LABEL)
                    val destination = label?.let { definitions[normalizeLabel(text(it))] }
                    if (destination == null) {
                        children(node.children, current)
                    } else {
                        val shown = node.child(MarkdownElementTypes.LINK_TEXT) ?: label
                        link(destination.removeSurrounding("<", ">"), shown.brackets(), current)
                    }
                }
                // Images are never loaded: the alt text stands in, as a link to a remote image.
                MarkdownElementTypes.IMAGE -> image(node, current)
                MarkdownElementTypes.AUTOLINK -> {
                    val target = node.children.filter {
                        it.type != MarkdownTokenTypes.LT && it.type != MarkdownTokenTypes.GT
                    }.joinToString("") { text(it) }
                    autolink(target, target, current)
                }
                GFMTokenTypes.GFM_AUTOLINK -> {
                    val value = text(node)
                    val target = if (value.startsWith("www.", ignoreCase = true)) "https://$value" else value
                    autolink(target, value, current)
                }
                MarkdownTokenTypes.EMAIL_AUTOLINK -> autolink("mailto:${text(node)}", text(node), current)
                MarkdownTokenTypes.HTML_TAG ->
                    append(if (LINE_BREAK_TAG.matches(text(node))) "\n" else text(node), current)
                else -> if (node.children.isEmpty()) append(text(node), current) else children(node.children, current)
            }
        }

        /** Children without [count] delimiter tokens at each end. */
        private fun ASTNode.inside(delimiter: IElementType, count: Int): List<ASTNode> {
            var from = 0
            var to = children.size
            while (from < count && from < to && children[from].type == delimiter) from++
            while (children.size - to < count && to > from && children[to - 1].type == delimiter) to--
            return children.subList(from, to)
        }

        /** Children of a "[...]" node without the brackets. */
        private fun ASTNode?.brackets(): List<ASTNode> =
            if (this == null || children.size < 2) emptyList() else children.subList(1, children.size - 1)

        private fun codeSpan(node: ASTNode, current: MdRun) {
            val value = StringBuilder()
            var start = false
            for (i in 1 until node.children.size - 1) {
                val child = node.children[i]
                val type = child.type
                if (start && (type == MarkdownTokenTypes.WHITE_SPACE || type == MarkdownTokenTypes.BLOCK_QUOTE)) continue
                start = type == MarkdownTokenTypes.EOL
                if (start) value.append(' ') else value.append(text(child))
            }
            var code = value.toString()
            if (code.length > 2 && code.startsWith(' ') && code.endsWith(' ') && code.isNotBlank()) {
                code = code.substring(1, code.length - 1)
            }
            if (inTable) code = code.replace("\\|", "|")
            append(code, current.copy(code = true))
        }

        private fun newLink(destination: String, current: MdRun): MdLink? {
            if (current.link != null) return null
            val url = aieSafeUrl(destination) ?: return null
            val citation = if (url.startsWith(CITATION_SCHEME, ignoreCase = true)) {
                url.substring(CITATION_SCHEME.length)
            } else {
                null
            }
            return MdLink(url, links++, citation)
        }

        private fun link(destination: String, label: List<ASTNode>, current: MdRun) {
            val link = newLink(decode(destination), current)
            if (link == null) {
                children(label, current)
                return
            }
            val styled = current.copy(link = link)
            if (label.isEmpty()) append(link.citation ?: link.url, styled) else children(label, styled)
        }

        private fun image(node: ASTNode, current: MdRun) {
            val target = node.children.lastOrNull()
            val reference = target?.child(MarkdownElementTypes.LINK_LABEL)
            val label = (target?.child(MarkdownElementTypes.LINK_TEXT) ?: reference).brackets()
            val written = target?.child(MarkdownElementTypes.LINK_DESTINATION)?.let { text(it) }
                ?: reference?.let { definitions[normalizeLabel(text(it))] }
            val destination = written?.removeSurrounding("<", ">").orEmpty()
            val url = decode(destination).trim()
            val remote = url.startsWith("http:", ignoreCase = true) || url.startsWith("https:", ignoreCase = true)
            val link = if (remote) newLink(url, current) else null
            val style = if (link == null) current else current.copy(link = link)
            if (label.isEmpty()) append("Image", style) else children(label, style)
        }

        private fun autolink(destination: String, shown: String, current: MdRun) {
            val link = newLink(destination, current)
            append(shown, if (link == null) current else current.copy(link = link))
        }
    }
}

private val ENTITIES = mapOf(
    "amp" to "&", "lt" to "<", "gt" to ">", "quot" to "\"", "apos" to "'", "nbsp" to " ",
    "copy" to "©", "reg" to "®", "trade" to "™", "deg" to "°", "plusmn" to "±",
    "times" to "×", "divide" to "÷", "middot" to "·", "bull" to "•",
    "hellip" to "…", "ndash" to "–", "mdash" to "—", "lsquo" to "‘",
    "rsquo" to "’", "ldquo" to "“", "rdquo" to "”", "larr" to "←", "rarr" to "→",
    "le" to "≤", "ge" to "≥", "ne" to "≠", "euro" to "€", "pound" to "£",
)

private val ESCAPE_OR_ENTITY = Regex("\\\\([!-/:-@\\[-`{-~])|&(#[0-9]{1,7}|#[xX][0-9a-fA-F]{1,6}|[a-zA-Z]{1,8});")

/** Resolves backslash escapes and common character references. */
private fun decode(value: String): String {
    if (value.indexOf('\\') < 0 && value.indexOf('&') < 0) return value
    return ESCAPE_OR_ENTITY.replace(value) { match ->
        val escaped = match.groups[1]?.value
        if (escaped != null) return@replace escaped
        val name = match.groupValues[2]
        if (!name.startsWith("#")) return@replace ENTITIES[name] ?: match.value
        val hex = name.length > 1 && (name[1] == 'x' || name[1] == 'X')
        val code = name.substring(if (hex) 2 else 1).toIntOrNull(if (hex) 16 else 10)
        if (code != null && code > 0 && Character.isValidCodePoint(code)) {
            String(Character.toChars(code))
        } else {
            match.value
        }
    }
}
