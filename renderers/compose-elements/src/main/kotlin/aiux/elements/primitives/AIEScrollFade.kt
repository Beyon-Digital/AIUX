package aiux.elements.primitives

import androidx.compose.foundation.gestures.ScrollableState
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.graphics.BlendMode
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import kotlin.math.min

private const val FadeFraction = 0.12f
private val FadeCap = 40.dp

/** Fade length in px: 12% of the viewport, capped at [capPx]. */
internal fun aieScrollFadeSize(viewportPx: Float, capPx: Float): Float = min(viewportPx * FadeFraction, capPx)

/**
 * Fades the left and right edges that have more content. Put it BEFORE the scroll modifier:
 * `Modifier.aieHorizontalScrollFade(state).horizontalScroll(state)`.
 * Follows layout direction. Set [reverseLayout] to match a reversed lazy list.
 */
fun Modifier.aieHorizontalScrollFade(state: ScrollableState, reverseLayout: Boolean = false): Modifier =
    aieScrollFade(state, horizontal = true, reverseLayout = reverseLayout)

/** Vertical version of [aieHorizontalScrollFade]; same ordering rule. */
fun Modifier.aieVerticalScrollFade(state: ScrollableState, reverseLayout: Boolean = false): Modifier =
    aieScrollFade(state, horizontal = false, reverseLayout = reverseLayout)

private fun Modifier.aieScrollFade(state: ScrollableState, horizontal: Boolean, reverseLayout: Boolean): Modifier =
    graphicsLayer(compositingStrategy = CompositingStrategy.Offscreen)
        .drawWithContent {
            drawContent()
            val extent = if (horizontal) size.width else size.height
            val fade = aieScrollFadeSize(extent, FadeCap.toPx())
            if (fade <= 0f) return@drawWithContent
            // Is the logical start drawn at the right / bottom edge?
            val flipped = reverseLayout != (horizontal && layoutDirection == LayoutDirection.Rtl)
            val atMin = if (flipped) state.canScrollForward else state.canScrollBackward
            val atMax = if (flipped) state.canScrollBackward else state.canScrollForward

            fun mask(from: Float, to: Float) {
                // Transparent at `from`, opaque from `to` onwards (the gradient clamps).
                val colors = listOf(Color.Transparent, Color.Black)
                val brush = if (horizontal) {
                    Brush.horizontalGradient(colors, startX = from, endX = to)
                } else {
                    Brush.verticalGradient(colors, startY = from, endY = to)
                }
                drawRect(brush, blendMode = BlendMode.DstIn)
            }
            if (atMin) mask(0f, fade)
            if (atMax) mask(extent, extent - fade)
        }
