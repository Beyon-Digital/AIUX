package aiux.elements.primitives

import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.composed
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.BlendMode
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.unit.LayoutDirection
import aiux.elements.foundation.rememberReduceMotion
import aiux.elements.theme.AIE
import aiux.elements.theme.AIEMotion

/**
 * Centre of the highlight band for [progress] in 0..1. The band starts fully off one edge and
 * ends fully off the other, travelling in reading direction.
 */
internal fun aieShimmerCenter(progress: Float, width: Float, halfBand: Float, rtl: Boolean): Float {
    val ltr = -halfBand + progress * (width + 2 * halfBand)
    return if (rtl) width - ltr else ltr
}

/**
 * Text shimmer for running states: `Text("Thinking", Modifier.aieShimmer(running))`.
 * While active the text is muted with a foreground highlight sweeping across it.
 * No effect when inactive or under reduced motion.
 */
fun Modifier.aieShimmer(active: Boolean = true): Modifier = composed {
    if (!active || rememberReduceMotion()) return@composed Modifier
    val progress by rememberInfiniteTransition(label = "shimmer").animateFloat(
        initialValue = 0f,
        targetValue = 1f,
        animationSpec = infiniteRepeatable(tween(AIEMotion.shimmer, easing = LinearEasing)),
        label = "progress",
    )
    val base = AIE.colors.mutedForeground
    val highlight = AIE.colors.foreground
    Modifier
        .graphicsLayer(compositingStrategy = CompositingStrategy.Offscreen)
        .drawWithContent {
            drawContent()
            val half = size.width / 2
            val center = aieShimmerCenter(progress, size.width, half, layoutDirection == LayoutDirection.Rtl)
            drawRect(
                brush = Brush.linearGradient(
                    colors = listOf(base, highlight, base),
                    start = Offset(center - half, 0f),
                    end = Offset(center + half, 0f),
                ),
                // Recolours only the glyphs already drawn.
                blendMode = BlendMode.SrcIn,
            )
        }
}
