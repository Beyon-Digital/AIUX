package aiux.elements.primitives

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import aiux.elements.icons.AIEIcon
import aiux.elements.icons.AIEIconName
import aiux.elements.theme.AIE
import aiux.elements.theme.AIESpace
import aiux.elements.theme.AIEType

enum class AIEMarkerVariant { Default, Border, Separator }

/**
 * Inline note in muted text.
 * - [AIEMarkerVariant.Default]: plain line.
 * - [AIEMarkerVariant.Border]: line with a bottom rule.
 * - [AIEMarkerVariant.Separator]: label centred between two rules.
 *
 * [running] shimmers the text. [trailing] sits after the text.
 * ```
 * AIEMarker("Checkpoint saved", variant = AIEMarkerVariant.Separator, icon = AIEIconName.Bookmark)
 * ```
 */
@Composable
fun AIEMarker(
    text: String,
    modifier: Modifier = Modifier,
    variant: AIEMarkerVariant = AIEMarkerVariant.Default,
    icon: AIEIconName? = null,
    running: Boolean = false,
    trailing: (@Composable RowScope.() -> Unit)? = null,
) {
    val colors = AIE.colors
    when (variant) {
        AIEMarkerVariant.Default -> Row(
            modifier = modifier.fillMaxWidth().padding(vertical = AIESpace.s2),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(AIESpace.s2),
        ) {
            AIEMarkerContent(text, icon, running, trailing, Modifier.weight(1f))
        }

        AIEMarkerVariant.Border -> Column(modifier = modifier.fillMaxWidth()) {
            Row(
                modifier = Modifier.fillMaxWidth().padding(vertical = AIESpace.s2),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(AIESpace.s2),
            ) {
                AIEMarkerContent(text, icon, running, trailing, Modifier.weight(1f))
            }
            Box(Modifier.fillMaxWidth().height(1.dp).background(colors.border))
        }

        AIEMarkerVariant.Separator -> Row(
            modifier = modifier.fillMaxWidth().padding(vertical = AIESpace.s2),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(AIESpace.s3),
        ) {
            Box(Modifier.weight(1f).height(1.dp).background(colors.border))
            // The label gives way (one line, ellipsis) so the trailing action keeps its full width.
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(AIESpace.s2),
            ) {
                AIEMarkerContent(text, icon, running, trailing, Modifier.weight(1f, fill = false))
            }
            Box(Modifier.weight(1f).height(1.dp).background(colors.border))
        }
    }
}

@Composable
private fun RowScope.AIEMarkerContent(
    text: String,
    icon: AIEIconName?,
    running: Boolean,
    trailing: (@Composable RowScope.() -> Unit)?,
    textModifier: Modifier,
) {
    if (icon != null) AIEIcon(name = icon, tint = AIE.colors.mutedForeground)
    Text(
        text = text,
        modifier = textModifier.aieShimmer(running),
        style = AIEType.sm,
        color = AIE.colors.mutedForeground,
        maxLines = 1,
        overflow = TextOverflow.Ellipsis,
    )
    trailing?.invoke(this)
}
