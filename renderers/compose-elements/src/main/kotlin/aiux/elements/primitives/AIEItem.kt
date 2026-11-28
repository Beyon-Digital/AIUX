package aiux.elements.primitives

import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.Layout
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.dp
import aiux.elements.icons.AIEIcon
import aiux.elements.icons.AIEIconName
import aiux.elements.theme.AIE
import aiux.elements.theme.AIERadius
import aiux.elements.theme.AIESize
import aiux.elements.theme.AIESpace
import aiux.elements.theme.AIEType
import kotlin.math.max

/**
 * Outline row with an optional icon, a title, an optional description and trailing [actions].
 * Actions sit at the end while the text can keep its minimum width beside them; otherwise they
 * wrap onto their own line below the text. [details] take the full width between the two, and
 * the actions then always sit below them.
 * ```
 * AIEItem(title = "Run tests?", description = "Runs in the project root.", icon = AIEIconName.Terminal) {
 *     AIEButton(onClick = deny, variant = AIEButtonVariant.Outline, size = AIEButtonSize.Sm) { Text("Deny") }
 * }
 * ```
 */
@Composable
fun AIEItem(
    title: String,
    modifier: Modifier = Modifier,
    description: String? = null,
    icon: AIEIconName? = null,
    details: (@Composable () -> Unit)? = null,
    actions: (@Composable RowScope.() -> Unit)? = null,
) {
    val colors = AIE.colors
    val gap = AIESpace.s3
    Layout(
        content = {
            Row(
                horizontalArrangement = Arrangement.spacedBy(AIESpace.s3),
                verticalAlignment = Alignment.Top,
            ) {
                if (icon != null) AIEIcon(name = icon, size = AIESize.iconLg, tint = colors.mutedForeground)
                Column(verticalArrangement = Arrangement.spacedBy(AIESpace.s1)) {
                    Text(
                        text = title,
                        style = AIEType.sm.copy(fontWeight = FontWeight.Medium),
                        color = colors.foreground,
                    )
                    if (description != null) {
                        Text(text = description, style = AIEType.sm, color = colors.mutedForeground)
                    }
                }
            }
            if (details != null) Column { details() }
            if (actions != null) {
                Row(
                    horizontalArrangement = Arrangement.spacedBy(AIESpace.s2),
                    verticalAlignment = Alignment.CenterVertically,
                ) { actions() }
            }
        },
        modifier = modifier
            .border(1.dp, colors.border, RoundedCornerShape(AIERadius.lg))
            .padding(AIESpace.s3),
    ) { measurables, constraints ->
        val maxWidth = constraints.maxWidth
        val gapPx = gap.roundToPx()
        val block = if (details == null) {
            null
        } else {
            measurables[1].measure(constraints.copy(minWidth = maxWidth, minHeight = 0))
        }
        val trailing = if (actions == null) null else measurables.last()
        val actions = trailing?.measure(constraints.copy(minWidth = 0))
        val textMin = measurables[0].minIntrinsicWidth(Constraints.Infinity)
        val sideBySide = block == null &&
            (actions == null || actions.width + gapPx + textMin <= maxWidth)
        val textWidth = if (actions == null || !sideBySide) maxWidth else maxWidth - gapPx - actions.width
        val text = measurables[0].measure(constraints.copy(minWidth = 0, maxWidth = textWidth))

        when {
            block != null -> {
                val blockTop = text.height + gapPx
                val actionsTop = blockTop + block.height + gapPx
                val height = if (actions == null) blockTop + block.height else actionsTop + actions.height
                layout(maxWidth, height) {
                    text.placeRelative(0, 0)
                    block.placeRelative(0, blockTop)
                    actions?.placeRelative(0, actionsTop)
                }
            }
            actions == null -> layout(maxWidth, text.height) {
                text.placeRelative(0, 0)
            }
            sideBySide -> {
                val height = max(text.height, actions.height)
                layout(maxWidth, height) {
                    text.placeRelative(0, (height - text.height) / 2)
                    actions.placeRelative(maxWidth - actions.width, (height - actions.height) / 2)
                }
            }
            else -> {
                val height = text.height + gapPx + actions.height
                layout(maxWidth, height) {
                    text.placeRelative(0, 0)
                    actions.placeRelative(0, text.height + gapPx)
                }
            }
        }
    }
}
