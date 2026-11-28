package aiux.elements.primitives

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.ProvideTextStyle
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.luminance
import androidx.compose.ui.unit.dp
import aiux.elements.model.AIEAlign
import aiux.elements.theme.AIE
import aiux.elements.theme.AIERadius
import aiux.elements.theme.AIESize
import aiux.elements.theme.AIESpace
import aiux.elements.theme.AIEType

enum class AIEBubbleVariant { Default, Secondary, Muted, Tinted, Outline, Ghost, Destructive }

/**
 * Message bubble. Max 80% of the row width, except [AIEBubbleVariant.Ghost] which is full width
 * with no padding. [reactions] are small pills overlapping the top or bottom edge, on the same
 * side as [align].
 * ```
 * AIEBubble(variant = AIEBubbleVariant.Muted, align = AIEAlign.END, reactions = listOf("👍")) {
 *     Text("Thanks, that works.")
 * }
 * ```
 */
@Composable
fun AIEBubble(
    modifier: Modifier = Modifier,
    variant: AIEBubbleVariant = AIEBubbleVariant.Default,
    align: AIEAlign = AIEAlign.START,
    reactions: List<String> = emptyList(),
    reactionsAtTop: Boolean = false,
    content: @Composable ColumnScope.() -> Unit,
) {
    val colors = AIE.colors
    val (container, foreground) = when (variant) {
        AIEBubbleVariant.Default -> colors.primary to colors.primaryForeground
        AIEBubbleVariant.Secondary -> colors.secondary to colors.secondaryForeground
        AIEBubbleVariant.Muted -> colors.muted to colors.foreground
        AIEBubbleVariant.Tinted -> colors.accent to colors.accentForeground
        AIEBubbleVariant.Outline, AIEBubbleVariant.Ghost -> Color.Transparent to colors.foreground
        AIEBubbleVariant.Destructive ->
            colors.destructive.copy(alpha = if (colors.background.luminance() < 0.5f) 0.2f else 0.1f) to colors.foreground
    }
    val ghost = variant == AIEBubbleVariant.Ghost
    val isEnd = align == AIEAlign.END
    val shape = RoundedCornerShape(AIERadius.xl)
    val hasReactions = reactions.isNotEmpty()
    val overlap = if (hasReactions) AIESpace.s3 else 0.dp
    val topEdge = if (isEnd) Alignment.TopEnd else Alignment.TopStart
    val bottomEdge = if (isEnd) Alignment.BottomEnd else Alignment.BottomStart

    BoxWithConstraints(modifier.fillMaxWidth()) {
        val widthModifier = if (ghost) Modifier.fillMaxWidth() else Modifier.widthIn(max = maxWidth * AIESize.bubbleMaxFraction)
        Box(
            modifier = Modifier
                .align(topEdge)
                .then(widthModifier)
                .padding(
                    top = if (hasReactions && reactionsAtTop) overlap else 0.dp,
                    bottom = if (hasReactions && !reactionsAtTop) overlap else 0.dp,
                ),
        ) {
            Column(
                // Ghost draws no shape: clipping with zero padding cut glyph overhangs and the caret.
                modifier = Modifier
                    .then(if (ghost) Modifier else Modifier.clip(shape).background(container))
                    .then(if (variant == AIEBubbleVariant.Outline) Modifier.border(1.dp, colors.input, shape) else Modifier)
                    .then(if (ghost) Modifier else Modifier.padding(horizontal = AIESpace.s3, vertical = AIESpace.s2)),
            ) {
                CompositionLocalProvider(LocalContentColor provides foreground) {
                    ProvideTextStyle(AIEType.sm) {
                        content()
                    }
                }
            }
        }
        if (hasReactions) {
            AIEReactionPill(
                reactions = reactions,
                modifier = Modifier
                    .align(if (reactionsAtTop) topEdge else bottomEdge)
                    .padding(horizontal = AIESpace.s3),
            )
        }
    }
}

/** Small muted pill, 24 dp tall, drawn over the bubble edge. */
@Composable
private fun AIEReactionPill(reactions: List<String>, modifier: Modifier = Modifier) {
    val colors = AIE.colors
    val shape = RoundedCornerShape(AIERadius.full)
    Box(
        modifier = modifier
            .height(AIESpace.s6)
            .clip(shape)
            .background(colors.background)
            .border(1.dp, colors.border, shape)
            .padding(horizontal = AIESpace.s2),
        contentAlignment = Alignment.Center,
    ) {
        Text(
            text = reactions.joinToString(" "),
            style = AIEType.xs,
            color = colors.mutedForeground,
        )
    }
}
