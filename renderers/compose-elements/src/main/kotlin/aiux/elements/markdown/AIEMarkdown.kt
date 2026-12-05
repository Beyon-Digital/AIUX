package aiux.elements.markdown

import aiux.elements.code.AIECodeBlock
import aiux.elements.icons.AIEIcon
import aiux.elements.icons.AIEIconName
import aiux.elements.theme.AIE
import aiux.elements.theme.AIEPalette
import aiux.elements.theme.AIERadius
import aiux.elements.theme.AIESize
import aiux.elements.theme.AIESpace
import aiux.elements.theme.AIEType
import androidx.compose.foundation.border
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.wrapContentSize
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.InlineTextContent
import androidx.compose.foundation.text.appendInlineContent
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.State
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.takeOrElse
import androidx.compose.ui.layout.Layout
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.LinkAnnotation
import androidx.compose.ui.text.Placeholder
import androidx.compose.ui.text.PlaceholderVerticalAlign
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextLinkStyles
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.text.withLink
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.IntSize
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp

/** Widest a table column grows before its text wraps. */
private val MAX_COLUMN = 240.dp
private val CHECK_SIZE = 12.dp

private class MarkdownContext(
    val onLink: State<(String) -> Unit>,
    val citation: (@Composable (id: String) -> Unit)?,
)

/**
 * Renders GitHub-flavoured markdown. While [streaming], unfinished syntax is closed or hidden.
 * Only http, https, mailto and `aiux-cite:` links can be tapped, and taps are reported to
 * [onLink]; nothing is opened here. With [citation], `aiux-cite:<id>` links render that content
 * inline instead of the link text.
 */
@Composable
fun AIEMarkdown(
    text: String,
    modifier: Modifier = Modifier,
    streaming: Boolean = false,
    color: Color = Color.Unspecified,
    onLink: (String) -> Unit = {},
    citation: (@Composable (id: String) -> Unit)? = null,
) {
    val blocks = remember(text, streaming) {
        aieParseMarkdown(if (streaming) aieCloseMarkdown(text) else text)
    }
    val latestOnLink = rememberUpdatedState(onLink)
    val context = remember(citation) { MarkdownContext(latestOnLink, citation) }
    val resolved = color.takeOrElse { AIE.colors.foreground }
    Blocks(blocks, resolved, context, modifier, spacedWide = true)
}

@Composable
private fun Blocks(
    blocks: List<MdBlock>,
    color: Color,
    context: MarkdownContext,
    modifier: Modifier = Modifier,
    spacedWide: Boolean = false,
) {
    Column(modifier, verticalArrangement = Arrangement.spacedBy(if (spacedWide) AIESpace.s3 else AIESpace.s1)) {
        for (block in blocks) Block(block, color, context)
    }
}

@Composable
private fun Block(block: MdBlock, color: Color, context: MarkdownContext) {
    val colors = AIE.colors
    when (block) {
        is MdBlock.Paragraph -> RunText(block.runs, AIEType.sm, color, context)
        is MdBlock.Heading -> {
            val style = when (block.level) {
                1 -> AIEType.xl
                2 -> AIEType.lg.copy(fontWeight = FontWeight.SemiBold)
                3 -> AIEType.base.copy(fontWeight = FontWeight.SemiBold)
                else -> AIEType.sm.copy(fontWeight = FontWeight.SemiBold)
            }
            RunText(block.runs, style, color, context, Modifier.semantics { heading() })
        }
        is MdBlock.Code -> AIECodeBlock(block.code, block.language, title = block.language)
        is MdBlock.Quote -> {
            val line = colors.border
            Blocks(
                block.blocks,
                colors.mutedForeground,
                context,
                Modifier
                    .fillMaxWidth()
                    .drawBehind {
                        val width = 2.dp.toPx()
                        val x = if (layoutDirection == LayoutDirection.Ltr) width / 2 else size.width - width / 2
                        drawLine(line, Offset(x, 0f), Offset(x, size.height), width)
                    }
                    .padding(start = AIESpace.s3),
            )
        }
        is MdBlock.Items -> Items(block, color, context)
        is MdBlock.Table -> Table(block, color, context)
        MdBlock.Rule -> HorizontalDivider(color = colors.border)
    }
}

@Composable
private fun Items(list: MdBlock.Items, color: Color, context: MarkdownContext) {
    val muted = AIE.colors.mutedForeground
    val lineHeight = with(LocalDensity.current) { AIEType.sm.lineHeight.toDp() }
    Column(verticalArrangement = Arrangement.spacedBy(AIESpace.s1)) {
        list.items.forEachIndexed { index, item ->
            Row(Modifier.fillMaxWidth()) {
                Box(
                    Modifier.widthIn(min = AIESpace.s6).padding(end = AIESpace.s2),
                    contentAlignment = Alignment.TopStart,
                ) {
                    val checked = item.checked
                    if (checked != null) {
                        Box(
                            Modifier
                                .height(lineHeight)
                                .semantics { contentDescription = if (checked) "Completed" else "Not completed" },
                            contentAlignment = Alignment.Center,
                        ) {
                            AIEIcon(AIEIconName.Square, size = AIESize.icon, tint = muted)
                            if (checked) AIEIcon(AIEIconName.Check, size = CHECK_SIZE, tint = color)
                        }
                    } else {
                        Text(
                            if (list.ordered) "${list.start + index}." else "•",
                            style = AIEType.sm.copy(fontFeatureSettings = "tnum"),
                            color = muted,
                        )
                    }
                }
                Blocks(item.blocks, color, context, Modifier.weight(1f))
            }
        }
    }
}

@Composable
private fun Table(table: MdBlock.Table, color: Color, context: MarkdownContext) {
    val columns = table.header.size
    if (columns == 0) return
    val border = AIE.colors.border
    val rows = listOf(table.header) + table.rows
    Box(Modifier.fillMaxWidth().horizontalScroll(rememberScrollState())) {
        Layout(
            modifier = Modifier.border(1.dp, border, RoundedCornerShape(AIERadius.md)),
            content = {
                rows.forEachIndexed { row, cells ->
                    cells.forEachIndexed { column, runs ->
                        Box(
                            Modifier
                                .drawBehind {
                                    if (row < rows.lastIndex) {
                                        drawLine(border, Offset(0f, size.height), Offset(size.width, size.height), 1.dp.toPx())
                                    }
                                }
                                .padding(horizontal = AIESpace.s3, vertical = AIESpace.s2),
                        ) {
                            val align = when (table.alignments.getOrNull(column)) {
                                MdAlign.Center -> TextAlign.Center
                                MdAlign.End -> TextAlign.End
                                else -> TextAlign.Start
                            }
                            val style = if (row == 0) AIEType.sm.copy(fontWeight = FontWeight.Medium) else AIEType.sm
                            RunText(runs, style.copy(textAlign = align), color, context, Modifier.fillMaxWidth())
                        }
                    }
                }
            },
        ) { cells, _ ->
            // Columns take their widest cell; rows their tallest.
            val cap = MAX_COLUMN.roundToPx()
            val widths = IntArray(columns) { column ->
                rows.indices.maxOf { row ->
                    cells[row * columns + column].maxIntrinsicWidth(Constraints.Infinity)
                }.coerceAtMost(cap)
            }
            val heights = IntArray(rows.size) { row ->
                (0 until columns).maxOf { column ->
                    cells[row * columns + column].maxIntrinsicHeight(widths[column])
                }
            }
            val placeables = cells.mapIndexed { index, cell ->
                cell.measure(Constraints.fixed(widths[index % columns], heights[index / columns]))
            }
            layout(widths.sum(), heights.sum()) {
                var y = 0
                for (row in rows.indices) {
                    var x = 0
                    for (column in 0 until columns) {
                        placeables[row * columns + column].placeRelative(x, y)
                        x += widths[column]
                    }
                    y += heights[row]
                }
            }
        }
    }
}

@Composable
private fun RunText(
    runs: List<MdRun>,
    style: TextStyle,
    color: Color,
    context: MarkdownContext,
    modifier: Modifier = Modifier,
) {
    val colors = AIE.colors
    val inlineCitations = context.citation != null
    val codeFamily = AIE.fonts.mono ?: FontFamily.Monospace
    val text = remember(runs, colors, inlineCitations, codeFamily) {
        annotate(runs, colors, context.onLink, inlineCitations, codeFamily)
    }
    val inline = HashMap<String, InlineTextContent>()
    val citation = context.citation
    // A citation button is taller than a line of body text, so buttons on neighbouring lines
    // need the roomier line height to stay apart.
    val roomy = citation != null && runs.any { it.link?.citation != null } &&
        style.lineHeight.value < AIEType.lg.lineHeight.value
    val lineStyle = if (roomy) style.copy(lineHeight = AIEType.lg.lineHeight) else style
    if (citation != null) {
        // The text reserves space for each citation, then adopts its measured size.
        val sizes = remember { mutableStateMapOf<Int, IntSize>() }
        val density = LocalDensity.current
        for (link in runs.mapNotNull { it.link }.distinct()) {
            val id = link.citation ?: continue
            val size = sizes[link.id]
            val placeholder = with(density) {
                Placeholder(
                    width = size?.width?.toSp() ?: AIEType.lg.lineHeight,
                    height = size?.height?.toSp() ?: style.lineHeight,
                    placeholderVerticalAlign = PlaceholderVerticalAlign.TextCenter,
                )
            }
            inline[citationKey(link)] = InlineTextContent(placeholder) {
                Box(
                    Modifier
                        .wrapContentSize(Alignment.CenterStart, unbounded = true)
                        .onSizeChanged { sizes[link.id] = it },
                ) { citation(id) }
            }
        }
    }
    Text(text, modifier, color = color, style = lineStyle, inlineContent = inline)
}

private fun citationKey(link: MdLink) = "aie-citation-${link.id}"

private fun annotate(
    runs: List<MdRun>,
    colors: AIEPalette,
    onLink: State<(String) -> Unit>,
    inlineCitations: Boolean,
    codeFamily: FontFamily,
): AnnotatedString = buildAnnotatedString {
    fun styled(run: MdRun) {
        val span = SpanStyle(
            fontWeight = if (run.bold) FontWeight.SemiBold else null,
            fontStyle = if (run.italic) FontStyle.Italic else null,
            textDecoration = if (run.strike) TextDecoration.LineThrough else null,
            fontFamily = if (run.code) codeFamily else null,
            background = if (run.code) colors.muted else Color.Unspecified,
        )
        withStyle(span) { append(run.text) }
    }
    val linkStyle = SpanStyle(textDecoration = TextDecoration.Underline, fontWeight = FontWeight.Medium)
    val activeStyle = linkStyle.copy(background = colors.accent)
    var i = 0
    while (i < runs.size) {
        val link = runs[i].link
        if (link == null) {
            styled(runs[i++])
            continue
        }
        var end = i + 1
        while (end < runs.size && runs[end].link == link) end++
        if (link.citation != null && inlineCitations) {
            val label = runs.subList(i, end).joinToString("") { it.text }
            appendInlineContent(citationKey(link), "[$label]")
        } else {
            val annotation = LinkAnnotation.Clickable(
                tag = link.url,
                styles = TextLinkStyles(style = linkStyle, focusedStyle = activeStyle, pressedStyle = activeStyle),
                linkInteractionListener = { onLink.value(link.url) },
            )
            withLink(annotation) { for (k in i until end) styled(runs[k]) }
        }
        i = end
    }
}
