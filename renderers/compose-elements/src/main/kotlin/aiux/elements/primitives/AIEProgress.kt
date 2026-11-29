package aiux.elements.primitives

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.ProgressBarRangeInfo
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.progressBarRangeInfo
import androidx.compose.ui.semantics.semantics
import aiux.elements.theme.AIE
import aiux.elements.theme.AIERadius
import aiux.elements.theme.AIESpace

/** Clamps to 0..1; NaN reads as 0. */
internal fun aieClampProgress(value: Float): Float = if (value.isNaN()) 0f else value.coerceIn(0f, 1f)

/**
 * 8 dp bar: primary fill on a muted track. [label] is the accessible name; the value is announced
 * as a progress bar range (0..1), so it is not drawn as text.
 * ```
 * AIEProgress(value = 0.4f, label = "Context used")
 * ```
 */
@Composable
fun AIEProgress(
    value: Float,
    label: String,
    modifier: Modifier = Modifier,
) {
    val colors = AIE.colors
    val fraction = aieClampProgress(value)
    Box(
        modifier = modifier
            .fillMaxWidth()
            .height(AIESpace.s2)
            .clip(RoundedCornerShape(AIERadius.full))
            .background(colors.muted)
            .semantics {
                contentDescription = label
                progressBarRangeInfo = ProgressBarRangeInfo(fraction, 0f..1f)
            },
    ) {
        Box(
            Modifier
                .fillMaxWidth(fraction)
                .fillMaxHeight()
                .background(colors.primary),
        )
    }
}
