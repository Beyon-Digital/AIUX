package aiux.elements.primitives

import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.PlainTooltip
import androidx.compose.material3.Text
import androidx.compose.material3.TooltipBox
import androidx.compose.material3.TooltipDefaults
import androidx.compose.material3.rememberTooltipState
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import aiux.elements.theme.AIE
import aiux.elements.theme.AIERadius
import aiux.elements.theme.AIEType

/**
 * Shows [text] on long press (or pointer hover) over [content]. A tooltip is extra help only:
 * icon-only controls still need their own accessibility label.
 *
 * ```
 * AIETooltip("Restore to this point") { AIEButton(onClick = restore) { Text("Restore") } }
 * ```
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun AIETooltip(
    text: String,
    modifier: Modifier = Modifier,
    content: @Composable () -> Unit,
) {
    val colors = AIE.colors
    TooltipBox(
        positionProvider = TooltipDefaults.rememberPlainTooltipPositionProvider(),
        tooltip = {
            PlainTooltip(
                shape = RoundedCornerShape(AIERadius.md),
                containerColor = colors.primary,
                contentColor = colors.primaryForeground,
            ) { Text(text, style = AIEType.xs) }
        },
        state = rememberTooltipState(),
        modifier = modifier,
        content = content,
    )
}
