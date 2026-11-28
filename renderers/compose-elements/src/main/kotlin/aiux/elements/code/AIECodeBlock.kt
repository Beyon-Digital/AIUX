package aiux.elements.code

import aiux.elements.icons.AIEIcon
import aiux.elements.icons.AIEIconName
import aiux.elements.theme.AIE
import aiux.elements.theme.AIEPalette
import aiux.elements.theme.AIERadius
import aiux.elements.theme.AIESize
import aiux.elements.theme.AIESpace
import aiux.elements.theme.AIEType
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalClipboardManager
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.delay

enum class AIECodeBlockSize { Default, Sm }

private const val COPIED_MILLIS = 2000L
private const val TINT = 0.1f

/**
 * A bordered block of highlighted code. With a [title] or [actions] it gets a header; otherwise the
 * copy button sits beside the code. [addedLines], [removedLines] and [highlightedLines] hold line
 * numbers as displayed, so the first line is [startLine]. [maxHeight] makes the body scroll.
 */
@Composable
fun AIECodeBlock(
    code: String,
    language: String? = null,
    modifier: Modifier = Modifier,
    title: String? = null,
    lineNumbers: Boolean = false,
    startLine: Int = 1,
    wrap: Boolean = false,
    size: AIECodeBlockSize = AIECodeBlockSize.Default,
    destructive: Boolean = false,
    addedLines: Set<Int> = emptySet(),
    removedLines: Set<Int> = emptySet(),
    highlightedLines: Set<Int> = emptySet(),
    maxHeight: Dp = Dp.Unspecified,
    showCopy: Boolean = true,
    actions: (@Composable RowScope.() -> Unit)? = null,
) {
    val colors = AIE.colors
    val lines = remember(code, language) { aieHighlight(code.withoutFinalNewline(), language) }
    val base = if (destructive) colors.destructive else colors.foreground
    val rendered = remember(lines, colors, base) { lines.map { annotate(it, colors, base) } }
    // Built on press: terminal output is joined from its tokens, without the escape codes.
    val copyText = {
        if (aieLanguage(language) == "ansi") {
            lines.joinToString("\n") { line -> line.joinToString("") { it.text } }
        } else {
            code
        }
    }
    val style = (if (size == AIECodeBlockSize.Sm) AIEType.monoXs else AIEType.mono).copy(color = base)
    val shape = RoundedCornerShape(AIERadius.lg)
    val header = title != null || actions != null

    Column(
        modifier
            .fillMaxWidth()
            .clip(shape)
            .background(if (destructive) colors.destructive.copy(alpha = TINT) else colors.card)
            .border(1.dp, if (destructive) colors.destructive else colors.border, shape),
    ) {
        if (header) {
            Row(
                Modifier.fillMaxWidth().heightIn(min = AIESize.control).padding(start = AIESpace.s3, end = AIESpace.s1),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(
                    title.orEmpty(),
                    modifier = Modifier.weight(1f),
                    style = AIEType.xs,
                    color = colors.mutedForeground,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                )
                actions?.invoke(this)
                if (showCopy) CopyButton(copyText)
            }
            HorizontalDivider(color = colors.border)
        }
        Row(Modifier.fillMaxWidth()) {
            val scroll = rememberScrollState()
            Box(
                Modifier
                    .weight(1f)
                    .then(if (maxHeight != Dp.Unspecified) Modifier.heightIn(max = maxHeight).verticalScroll(scroll) else Modifier),
            ) {
                // Code reads left to right in every locale.
                CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Ltr) {
                    CodeLines(
                        rendered, style, lineNumbers, startLine, wrap,
                        addedLines, removedLines, highlightedLines,
                    )
                }
            }
            if (!header && showCopy) CopyButton(copyText)
        }
    }
}

@Composable
private fun CodeLines(
    lines: List<AnnotatedString>,
    style: TextStyle,
    lineNumbers: Boolean,
    startLine: Int,
    wrap: Boolean,
    added: Set<Int>,
    removed: Set<Int>,
    highlighted: Set<Int>,
) {
    val colors = AIE.colors
    // fillMaxWidth before horizontalScroll keeps short content at least as wide as the viewport.
    val container = Modifier.fillMaxWidth()
        .then(if (wrap) Modifier else Modifier.horizontalScroll(rememberScrollState()))
        .padding(vertical = AIESpace.s3)
    val diff = added.isNotEmpty() || removed.isNotEmpty()

    if (!lineNumbers && !diff && highlighted.isEmpty()) {
        val joined = remember(lines) {
            buildAnnotatedString {
                lines.forEachIndexed { index, line ->
                    if (index > 0) append('\n')
                    append(line)
                }
            }
        }
        Box(container) {
            Text(joined, Modifier.padding(horizontal = AIESpace.s3), style = style, softWrap = wrap)
        }
        return
    }

    val digits = maxOf(startLine.toString().length, (startLine + lines.size - 1).toString().length)
    Box(container) {
        Column(if (wrap) Modifier.fillMaxWidth() else Modifier.width(IntrinsicSize.Max)) {
            lines.forEachIndexed { index, line ->
                val number = startLine + index
                val isAdded = number in added
                val isRemoved = number in removed
                val isHighlighted = number in highlighted
                val tint = when {
                    isAdded -> colors.success.copy(alpha = TINT)
                    isRemoved -> colors.destructive.copy(alpha = TINT)
                    isHighlighted -> colors.muted
                    else -> Color.Transparent
                }
                Row(
                    Modifier
                        .fillMaxWidth()
                        .background(tint)
                        // A bar as well as a tint, so highlighting is not colour alone.
                        .drawBehind {
                            if (isHighlighted) drawRect(colors.ring, size = Size(2.dp.toPx(), this.size.height))
                        }
                        .padding(horizontal = AIESpace.s3),
                ) {
                    if (lineNumbers) {
                        Text(
                            number.toString().padStart(digits),
                            Modifier.padding(end = AIESpace.s3).clearAndSetSemantics {},
                            style = style,
                            color = colors.mutedForeground,
                            softWrap = false,
                        )
                    }
                    if (diff) {
                        val label = when {
                            isAdded -> "Added line"
                            isRemoved -> "Removed line"
                            else -> null
                        }
                        Text(
                            if (isAdded) "+" else if (isRemoved) "-" else " ",
                            Modifier.padding(end = AIESpace.s2).then(
                                if (label == null) {
                                    Modifier.clearAndSetSemantics {}
                                } else {
                                    Modifier.clearAndSetSemantics { contentDescription = label }
                                },
                            ),
                            style = style,
                            color = if (isRemoved) colors.destructive else colors.success,
                        )
                    }
                    Text(line, if (wrap) Modifier.weight(1f) else Modifier, style = style, softWrap = wrap)
                }
            }
        }
    }
}

@Composable
private fun CopyButton(text: () -> String) {
    val clipboard = LocalClipboardManager.current
    var presses by remember { mutableIntStateOf(0) }
    var copied by remember { mutableStateOf(false) }
    LaunchedEffect(presses) {
        if (presses > 0) {
            copied = true
            delay(COPIED_MILLIS)
            copied = false
        }
    }
    IconButton(
        onClick = {
            clipboard.setText(AnnotatedString(text()))
            presses++
        },
        // The live region makes screen readers announce "Copied".
        modifier = Modifier.semantics {
            liveRegion = LiveRegionMode.Polite
            contentDescription = if (copied) "Copied" else "Copy code"
        },
    ) {
        AIEIcon(if (copied) AIEIconName.Check else AIEIconName.Copy, tint = AIE.colors.mutedForeground)
    }
}

private fun String.withoutFinalNewline(): String =
    if (endsWith("\r\n")) dropLast(2) else removeSuffix("\n")

private fun annotate(line: List<AIEToken>, colors: AIEPalette, base: Color): AnnotatedString =
    buildAnnotatedString {
        for (token in line) {
            val style = SpanStyle(
                color = tokenColor(token, colors, base),
                fontWeight = if (token.bold) FontWeight.SemiBold else null,
            )
            withStyle(style) { append(token.text) }
        }
    }

private fun tokenColor(token: AIEToken, colors: AIEPalette, base: Color): Color {
    token.ansi?.let { ansi ->
        return when (ansi) {
            AIEAnsiColor.Black, AIEAnsiColor.White -> base
            AIEAnsiColor.Red -> colors.destructive
            AIEAnsiColor.Green -> colors.success
            AIEAnsiColor.Yellow -> colors.warning
            AIEAnsiColor.Blue -> colors.syntaxNumber
            AIEAnsiColor.Magenta -> colors.syntaxFunction
            AIEAnsiColor.Cyan -> colors.syntaxString
            AIEAnsiColor.Gray -> colors.mutedForeground
        }
    }
    return when (token.kind) {
        AIETokenKind.Keyword -> colors.syntaxKeyword
        AIETokenKind.String -> colors.syntaxString
        AIETokenKind.Comment -> colors.syntaxComment
        AIETokenKind.Number -> colors.syntaxNumber
        AIETokenKind.Function -> colors.syntaxFunction
        AIETokenKind.Type -> colors.syntaxType
        AIETokenKind.Plain -> base
    }
}
