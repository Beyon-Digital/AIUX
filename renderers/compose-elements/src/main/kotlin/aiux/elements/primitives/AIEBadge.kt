package aiux.elements.primitives

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import aiux.elements.icons.AIEIcon
import aiux.elements.icons.AIEIconName
import aiux.elements.theme.AIE
import aiux.elements.theme.AIERadius
import aiux.elements.theme.AIESpace
import aiux.elements.theme.AIEType

enum class AIEBadgeVariant { Secondary, Outline }

/**
 * Small pill label. The icon is decorative; the text is the accessible name.
 * ```
 * AIEBadge("Beta", variant = AIEBadgeVariant.Outline)
 * ```
 */
@Composable
fun AIEBadge(
    text: String,
    modifier: Modifier = Modifier,
    variant: AIEBadgeVariant = AIEBadgeVariant.Secondary,
    icon: AIEIconName? = null,
) {
    val colors = AIE.colors
    val shape = RoundedCornerShape(AIERadius.full)
    val secondary = variant == AIEBadgeVariant.Secondary
    val container = if (secondary) colors.secondary else Color.Transparent
    val foreground = if (secondary) colors.secondaryForeground else colors.foreground
    Row(
        modifier = modifier
            .clip(shape)
            .background(container)
            .then(if (secondary) Modifier else Modifier.border(1.dp, colors.input, shape))
            .padding(horizontal = AIESpace.s2, vertical = AIESpace.s1),
        horizontalArrangement = Arrangement.spacedBy(AIESpace.s1),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        if (icon != null) AIEIcon(name = icon, tint = foreground)
        Text(
            text = text,
            style = AIEType.xs.copy(fontWeight = FontWeight.Medium),
            color = foreground,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
        )
    }
}
