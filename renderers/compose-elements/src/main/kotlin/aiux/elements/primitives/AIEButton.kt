package aiux.elements.primitives

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsFocusedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.ProvideTextStyle
import androidx.compose.material3.minimumInteractiveComponentSize
import androidx.compose.material3.ripple
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.luminance
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription as semanticsDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import aiux.elements.icons.AIEIcon
import aiux.elements.icons.AIEIconName
import aiux.elements.theme.AIE
import aiux.elements.theme.AIERadius
import aiux.elements.theme.AIESize
import aiux.elements.theme.AIESpace
import aiux.elements.theme.AIEType

enum class AIEButtonVariant { Primary, Outline, Secondary, Ghost, Destructive, Link }

/** [height] is the visual height; the touch target is always at least 48 dp. */
enum class AIEButtonSize(val height: Dp, val iconOnly: Boolean) {
    Default(AIESize.control, false),
    Sm(AIESize.controlSm, false),
    Xs(AIESize.controlXs, false),
    Icon(AIESize.control, true),
    IconSm(AIESize.controlSm, true),
    IconXs(AIESize.controlXs, true),
}

/** 2 dp ring drawn 2 dp outside the element. Apply before any clip. */
internal fun Modifier.aieFocusRing(visible: Boolean, color: Color, radius: Dp): Modifier =
    drawWithContent {
        drawContent()
        if (visible) {
            val stroke = 2.dp.toPx()
            val out = 2.dp.toPx() + stroke / 2
            drawRoundRect(
                color = color,
                topLeft = Offset(-out, -out),
                size = Size(size.width + 2 * out, size.height + 2 * out),
                cornerRadius = CornerRadius(radius.toPx() + out),
                style = Stroke(stroke),
            )
        }
    }

/**
 * ```
 * AIEButton(onClick = approve, size = AIEButtonSize.Sm, icon = AIEIconName.Check) { Text("Approve") }
 * AIEButton(onClick = copy, size = AIEButtonSize.IconSm, variant = AIEButtonVariant.Ghost,
 *     contentDescription = "Copy") { AIEIcon(AIEIconName.Copy) }
 * ```
 * @param icon optional leading icon; the spinner takes its place while [loading].
 * @param loading shows a spinner and disables the button. Icon sizes show only the spinner.
 * @param contentDescription required for icon-only buttons.
 */
@Composable
fun AIEButton(
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    variant: AIEButtonVariant = AIEButtonVariant.Primary,
    size: AIEButtonSize = AIEButtonSize.Default,
    enabled: Boolean = true,
    loading: Boolean = false,
    contentDescription: String? = null,
    icon: AIEIconName? = null,
    content: @Composable RowScope.() -> Unit,
) {
    val colors = AIE.colors
    val clickable = enabled && !loading
    val container = when (variant) {
        AIEButtonVariant.Primary -> colors.primary
        AIEButtonVariant.Secondary -> colors.secondary
        AIEButtonVariant.Outline -> colors.background
        AIEButtonVariant.Destructive ->
            // Tint is stronger on dark surfaces so the fill stays visible.
            colors.destructive.copy(alpha = if (colors.background.luminance() < 0.5f) 0.2f else 0.1f)
        AIEButtonVariant.Ghost, AIEButtonVariant.Link -> Color.Transparent
    }
    val foreground = when (variant) {
        AIEButtonVariant.Primary -> colors.primaryForeground
        AIEButtonVariant.Secondary -> colors.secondaryForeground
        AIEButtonVariant.Destructive -> colors.destructive
        AIEButtonVariant.Link -> colors.primary
        AIEButtonVariant.Outline, AIEButtonVariant.Ghost -> colors.foreground
    }
    val shape = RoundedCornerShape(AIERadius.md)
    val interaction = remember { MutableInteractionSource() }
    val focused by interaction.collectIsFocusedAsState()
    val padding = when (size) {
        AIEButtonSize.Default -> AIESpace.s4
        AIEButtonSize.Sm -> AIESpace.s3
        AIEButtonSize.Xs -> AIESpace.s2
        else -> 0.dp
    }
    val gap = if (size == AIEButtonSize.Xs) AIESpace.s1 else AIESpace.s2
    val textStyle = AIEType.sm.copy(
        fontWeight = FontWeight.Medium,
        textDecoration = if (variant == AIEButtonVariant.Link) TextDecoration.Underline else null,
    )

    Row(
        modifier = modifier
            .minimumInteractiveComponentSize()
            .alpha(if (clickable) 1f else 0.5f)
            // Text buttons may grow with font scale; icon buttons stay square.
            .then(if (size.iconOnly) Modifier.size(size.height) else Modifier.heightIn(min = size.height))
            .aieFocusRing(focused, colors.ring, AIERadius.md)
            .clip(shape)
            .background(container)
            .then(
                if (variant == AIEButtonVariant.Outline) Modifier.border(1.dp, colors.input, shape) else Modifier,
            )
            .clickable(
                interactionSource = interaction,
                indication = ripple(),
                enabled = clickable,
                role = Role.Button,
                onClick = onClick,
            )
            .then(
                if (contentDescription != null) {
                    Modifier.semantics { semanticsDescription = contentDescription }
                } else {
                    Modifier
                },
            )
            .padding(horizontal = padding),
        horizontalArrangement = Arrangement.spacedBy(gap, Alignment.CenterHorizontally),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        CompositionLocalProvider(LocalContentColor provides foreground) {
            ProvideTextStyle(textStyle) {
                if (loading) AIESpinner() else if (icon != null) AIEIcon(icon)
                if (!(loading && size.iconOnly)) content()
            }
        }
    }
}
