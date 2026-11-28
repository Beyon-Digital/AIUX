package aiux.elements.elements

import aiux.elements.foundation.AIEEventHandler
import aiux.elements.icons.AIEIcon
import aiux.elements.icons.AIEIconName
import aiux.elements.model.AIEInlineCitationData
import aiux.elements.model.AIESourceData
import aiux.elements.primitives.AIEButton
import aiux.elements.primitives.AIEButtonSize
import aiux.elements.primitives.AIEButtonVariant
import aiux.elements.primitives.AIEPopover
import aiux.elements.primitives.aieFocusRing
import aiux.elements.theme.AIE
import aiux.elements.theme.AIERadius
import aiux.elements.theme.AIESpace
import aiux.elements.theme.AIEType
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsFocusedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.wrapContentSize
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.InlineTextContent
import androidx.compose.foundation.text.appendInlineContent
import androidx.compose.material3.LocalMinimumInteractiveComponentSize
import androidx.compose.material3.Text
import androidx.compose.material3.ripple
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.Placeholder
import androidx.compose.ui.text.PlaceholderVerticalAlign
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.IntSize
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp

// Presentation: pure, no Compose.

/** [label] is null when there is nothing to cite. */
data class AIEInlineCitationPresentation(
    val label: String? = null,
    /** What a screen reader says for the button. */
    val accessibilityLabel: String? = null,
)

/** The host, or the title of a source without a URL, so the button always says what it cites. */
internal fun aieCitationName(source: AIESourceData): String =
    if (source.url.isNotEmpty()) {
        aieSourceHost(source.url)
    } else {
        source.title?.takeIf { it.isNotEmpty() } ?: "Source"
    }

/** "host", or "host +N" when there are more sources; the title stands in for a missing URL. */
fun aieInlineCitationPresentation(data: AIEInlineCitationData): AIEInlineCitationPresentation {
    val first = data.sources.firstOrNull() ?: return AIEInlineCitationPresentation()
    val name = aieCitationName(first)
    val more = data.sources.size - 1
    return if (more == 0) {
        AIEInlineCitationPresentation(name, "Source: $name")
    } else {
        AIEInlineCitationPresentation("$name +$more", "Sources: $name and $more more")
    }
}

// Slot components.

// A long host name truncates instead of widening the line it sits in.
private val CitationMaxWidth = AIESpace.s16 * 3
private const val CitationSlot = "aie-inline-citation"

/**
 * The citation button. Pressing it opens the sources in a popover, or a bottom sheet on compact
 * windows. It takes only its visual height so it can sit inside a line of text; Compose still
 * gives it a 48 dp touch target. Renders nothing without sources.
 * ```
 * AIEInlineCitation(sources, onOpen = { source -> open(source.url) })
 * ```
 */
@Composable
fun AIEInlineCitation(
    sources: List<AIESourceData>,
    modifier: Modifier = Modifier,
    onOpen: (AIESourceData) -> Unit = {},
) {
    val presentation = aieInlineCitationPresentation(AIEInlineCitationData(sources = sources))
    val label = presentation.label ?: return
    AIEPopover(
        modifier = modifier,
        title = "Sources",
        trigger = { open ->
            CompositionLocalProvider(LocalMinimumInteractiveComponentSize provides 0.dp) {
                AIEButton(
                    onClick = open,
                    modifier = Modifier.widthIn(max = CitationMaxWidth),
                    variant = AIEButtonVariant.Secondary,
                    size = AIEButtonSize.Xs,
                    contentDescription = presentation.accessibilityLabel,
                ) {
                    Text(label, style = AIEType.xs, maxLines = 1, overflow = TextOverflow.Ellipsis)
                }
            }
        },
    ) {
        sources.forEach { source ->
            key(source.id) { AIEInlineCitationSource(source, onOpen = { onOpen(source) }) }
        }
    }
}

/** One source: title (or host), host and quote. The whole block opens the source. */
@Composable
fun AIEInlineCitationSource(
    source: AIESourceData,
    modifier: Modifier = Modifier,
    onOpen: () -> Unit = {},
) {
    val colors = AIE.colors
    val interaction = remember { MutableInteractionSource() }
    val focused by interaction.collectIsFocusedAsState()
    Column(
        modifier = modifier
            .fillMaxWidth()
            .heightIn(min = AIESpace.s12)
            .aieFocusRing(focused, colors.ring, AIERadius.md)
            .clip(RoundedCornerShape(AIERadius.md))
            .clickable(
                interactionSource = interaction,
                indication = ripple(),
                onClickLabel = "Open source",
                role = Role.Button,
                onClick = onOpen,
            ),
        verticalArrangement = Arrangement.spacedBy(AIESpace.s1),
    ) {
        Row(horizontalArrangement = Arrangement.spacedBy(AIESpace.s2)) {
            Text(
                aieSourceTitle(source).ifEmpty { aieCitationName(source) },
                modifier = Modifier.weight(1f),
                style = AIEType.sm.copy(fontWeight = FontWeight.Medium),
            )
            AIEIcon(AIEIconName.ArrowUpRight)
        }
        if (source.url.isNotEmpty()) {
            Text(aieSourceHost(source.url), style = AIEType.xs, color = colors.mutedForeground)
        }
        val quote = source.quote
        if (!quote.isNullOrEmpty()) {
            val line = colors.border
            Text(
                quote,
                modifier = Modifier
                    .drawBehind {
                        val width = 2.dp.toPx()
                        val x = if (layoutDirection == LayoutDirection.Ltr) width / 2 else size.width - width / 2
                        drawLine(line, Offset(x, 0f), Offset(x, size.height), width)
                    }
                    .padding(start = AIESpace.s3),
                style = AIEType.sm,
                color = colors.mutedForeground,
            )
        }
    }
}

/** A sentence with its citation button flowing after the last word. */
@Composable
private fun CitedSentence(
    text: String,
    modifier: Modifier,
    citation: @Composable () -> Unit,
) {
    // The text reserves space for the button, then adopts its measured size.
    var measured by remember { mutableStateOf<IntSize?>(null) }
    val placeholder = with(LocalDensity.current) {
        Placeholder(
            width = measured?.width?.toSp() ?: AIEType.lg.lineHeight,
            height = measured?.height?.toSp() ?: AIEType.sm.lineHeight,
            placeholderVerticalAlign = PlaceholderVerticalAlign.TextCenter,
        )
    }
    Text(
        text = buildAnnotatedString {
            append(text)
            append(" ")
            appendInlineContent(CitationSlot, "[source]")
        },
        modifier = modifier,
        color = AIE.colors.foreground,
        style = AIEType.sm,
        inlineContent = mapOf(
            CitationSlot to InlineTextContent(placeholder) {
                Box(
                    Modifier
                        .wrapContentSize(Alignment.CenterStart, unbounded = true)
                        .onSizeChanged { measured = it },
                ) {
                    // 8 dp between the sentence and the button; the measured size includes the gap.
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Spacer(Modifier.width(AIESpace.s2))
                        citation()
                    }
                }
            },
        ),
    )
}

// Data view.

/** A cited sentence drawn from data. Renders nothing without text or sources. */
@Composable
fun AIEInlineCitationView(
    data: AIEInlineCitationData,
    onEvent: AIEEventHandler = {},
    modifier: Modifier = Modifier,
) {
    val text = data.text?.takeIf { it.isNotEmpty() }
    val citation: @Composable (Modifier) -> Unit = { slot ->
        key(data.sources.map { it.id }) {
            AIEInlineCitation(data.sources, slot, onOpen = { onEvent(aieSourceOpenEvent(it)) })
        }
    }
    when {
        data.sources.isEmpty() ->
            if (text != null) Text(text, modifier, color = AIE.colors.foreground, style = AIEType.sm)
        text == null -> citation(modifier)
        else -> CitedSentence(text, modifier) { citation(Modifier) }
    }
}
