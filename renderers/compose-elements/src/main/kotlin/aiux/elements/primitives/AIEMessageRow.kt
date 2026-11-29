package aiux.elements.primitives

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.text.font.FontWeight
import aiux.elements.model.AIEAlign
import aiux.elements.theme.AIE
import aiux.elements.theme.AIESize
import aiux.elements.theme.AIESpace
import aiux.elements.theme.AIEType

/**
 * One message: optional avatar at the bottom, a column with [header], [content] and [footer].
 * [AIEAlign.END] mirrors the row so the avatar and text sit on the right. The footer follows
 * the same alignment.
 * ```
 * AIEMessageRow(align = AIEAlign.START, header = "Assistant", footer = { Text("12:04") }) {
 *     AIEBubble(variant = AIEBubbleVariant.Ghost) { Text("Here is the summary.") }
 * }
 * ```
 */
@Composable
fun AIEMessageRow(
    align: AIEAlign,
    modifier: Modifier = Modifier,
    avatar: (@Composable () -> Unit)? = null,
    header: String? = null,
    footer: (@Composable RowScope.() -> Unit)? = null,
    content: @Composable ColumnScope.() -> Unit,
) {
    val colors = AIE.colors
    val isEnd = align == AIEAlign.END
    val itemAlignment = if (isEnd) Alignment.End else Alignment.Start
    Row(
        modifier = modifier.fillMaxWidth(),
        verticalAlignment = Alignment.Bottom,
        horizontalArrangement = if (isEnd) {
            Arrangement.spacedBy(AIESpace.s2, Alignment.End)
        } else {
            Arrangement.spacedBy(AIESpace.s2)
        },
    ) {
        if (!isEnd) MessageAvatar(avatar)
        Column(
            modifier = Modifier.weight(1f, fill = false),
            horizontalAlignment = itemAlignment,
            verticalArrangement = Arrangement.spacedBy(AIESpace.s2),
        ) {
            if (header != null) {
                Text(
                    text = header,
                    modifier = Modifier.padding(horizontal = AIESpace.s3),
                    style = AIEType.xs.copy(fontWeight = FontWeight.Medium),
                    color = colors.mutedForeground,
                )
            }
            content()
            if (footer != null) {
                Row(
                    modifier = Modifier.padding(horizontal = AIESpace.s3),
                    horizontalArrangement = if (isEnd) {
                        Arrangement.spacedBy(AIESpace.s1, Alignment.End)
                    } else {
                        Arrangement.spacedBy(AIESpace.s1)
                    },
                    verticalAlignment = Alignment.CenterVertically,
                ) { footer() }
            }
        }
        if (isEnd) MessageAvatar(avatar)
    }
}

@Composable
private fun MessageAvatar(avatar: (@Composable () -> Unit)?) {
    if (avatar == null) return
    Box(
        modifier = Modifier.size(AIESize.controlSm).clip(CircleShape),
        contentAlignment = Alignment.Center,
    ) { avatar() }
}
