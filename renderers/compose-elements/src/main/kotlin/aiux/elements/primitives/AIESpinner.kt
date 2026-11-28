package aiux.elements.primitives

import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.material3.LocalContentColor
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.unit.Dp
import aiux.elements.foundation.rememberReduceMotion
import aiux.elements.icons.AIEIcon
import aiux.elements.icons.AIEIconName
import aiux.elements.theme.AIESize

private const val SpinMillis = 1000

/** Rotating loader-circle, announced as "Loading". Static under reduced motion. */
@Composable
fun AIESpinner(
    modifier: Modifier = Modifier,
    size: Dp = AIESize.icon,
    tint: Color = LocalContentColor.current,
) {
    val spin = if (rememberReduceMotion()) {
        Modifier
    } else {
        val angle by rememberInfiniteTransition(label = "spinner").animateFloat(
            initialValue = 0f,
            targetValue = 360f,
            animationSpec = infiniteRepeatable(tween(SpinMillis, easing = LinearEasing)),
            label = "angle",
        )
        // Read inside the layer block: rotates without recomposing.
        Modifier.graphicsLayer { rotationZ = angle }
    }
    AIEIcon(AIEIconName.LoaderCircle, modifier.then(spin), size, tint, contentDescription = "Loading")
}
