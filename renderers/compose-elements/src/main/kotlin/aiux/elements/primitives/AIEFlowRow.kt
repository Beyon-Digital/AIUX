package aiux.elements.primitives

import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.Layout
import androidx.compose.ui.layout.Placeable
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.constrainHeight
import androidx.compose.ui.unit.constrainWidth
import androidx.compose.ui.unit.dp

/**
 * A wrapping row with items centred in each line.
 *
 * Compose's `FlowRow` is experimental and its JVM signature changes between releases, so an app
 * that resolves a newer Compose than this library was built with crashes with `NoSuchMethodError`
 * (Expo SDK 57 development builds do).
 */
@Composable
internal fun AIEFlowRow(
    spacing: Dp,
    modifier: Modifier = Modifier,
    lineSpacing: Dp = 0.dp,
    content: @Composable () -> Unit,
) {
    Layout(content, modifier) { measurables, constraints ->
        val gap = spacing.roundToPx()
        val lineGap = lineSpacing.roundToPx()
        val lines = mutableListOf<MutableList<Placeable>>()
        var lineWidth = 0
        var widest = 0
        for (measurable in measurables) {
            val item = measurable.measure(constraints.copy(minWidth = 0, minHeight = 0))
            if (lines.isEmpty() || lineWidth + gap + item.width > constraints.maxWidth) {
                lines += mutableListOf(item)
                lineWidth = item.width
            } else {
                lines.last() += item
                lineWidth += gap + item.width
            }
            widest = maxOf(widest, lineWidth)
        }
        val heights = lines.map { line -> line.maxOf { it.height } }
        val height = heights.sum() + lineGap * (lines.size - 1).coerceAtLeast(0)
        layout(constraints.constrainWidth(widest), constraints.constrainHeight(height)) {
            var y = 0
            lines.forEachIndexed { index, line ->
                var x = 0
                for (item in line) {
                    item.placeRelative(x, y + (heights[index] - item.height) / 2)
                    x += item.width + gap
                }
                y += heights[index] + lineGap
            }
        }
    }
}
