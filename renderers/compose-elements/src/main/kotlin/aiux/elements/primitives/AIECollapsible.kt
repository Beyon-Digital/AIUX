package aiux.elements.primitives

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.EnterTransition
import androidx.compose.animation.ExitTransition
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.snap
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsFocusedAsState
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.ripple
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.Saver
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.layout
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.collapse
import androidx.compose.ui.semantics.expand
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import aiux.elements.foundation.rememberReduceMotion
import aiux.elements.theme.AIE
import aiux.elements.theme.AIEMotion
import aiux.elements.theme.AIERadius
import aiux.elements.theme.AIESize

/** The open-state rule for every element: the reader's choice wins over the automatic value. */
fun aieIsOpen(userChoice: Boolean?, automatic: Boolean): Boolean = userChoice ?: automatic

/** Holds only the reader's choice; the automatic value is passed in on every read. */
@Stable
class AIEOpenState(initialChoice: Boolean? = null) {
    var userChoice: Boolean? by mutableStateOf(initialChoice)
        private set

    fun isOpen(automatic: Boolean): Boolean = aieIsOpen(userChoice, automatic)

    /** Record the reader's toggle. */
    fun choose(open: Boolean) {
        userChoice = open
    }

    companion object {
        val Saver: Saver<AIEOpenState, Int> = Saver(
            save = { state ->
                when (state.userChoice) {
                    null -> -1
                    false -> 0
                    true -> 1
                }
            },
            restore = { AIEOpenState(if (it < 0) null else it == 1) },
        )
    }
}

/**
 * Survives recomposition, scrolling and configuration changes.
 * ```
 * val state = rememberAIEOpenState()
 * AIECollapsible(open = state.isOpen(automatic = streaming), onOpenChange = state::choose, ...)
 * ```
 */
@Composable
fun rememberAIEOpenState(): AIEOpenState = rememberSaveable(saver = AIEOpenState.Saver) { AIEOpenState() }

/**
 * A trigger row that shows or hides [content]. Content fades; height never animates.
 *
 * @param trigger contents of the pressable row (read by TalkBack as an expandable button).
 * @param keepMounted keep content composed while closed, preserving its state.
 * @param trailing separate actions beside the trigger (for example copy buttons).
 */
@Composable
fun AIECollapsible(
    open: Boolean,
    onOpenChange: (Boolean) -> Unit,
    trigger: @Composable RowScope.() -> Unit,
    modifier: Modifier = Modifier,
    keepMounted: Boolean = false,
    trailing: (@Composable RowScope.() -> Unit)? = null,
    content: @Composable () -> Unit,
) {
    val reduceMotion = rememberReduceMotion()
    val interaction = remember { MutableInteractionSource() }
    val focused by interaction.collectIsFocusedAsState()

    Column(modifier) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Row(
                modifier = Modifier
                    .weight(1f)
                    .heightIn(min = AIESize.control)
                    .aieFocusRing(focused, AIE.colors.ring, AIERadius.sm)
                    .clip(RoundedCornerShape(AIERadius.sm))
                    .clickable(
                        interactionSource = interaction,
                        indication = ripple(),
                        role = Role.Button,
                    ) { onOpenChange(!open) }
                    .semantics {
                        stateDescription = if (open) "Expanded" else "Collapsed"
                        if (open) {
                            collapse { onOpenChange(false); true }
                        } else {
                            expand { onOpenChange(true); true }
                        }
                    },
                verticalAlignment = Alignment.CenterVertically,
                content = trigger,
            )
            trailing?.invoke(this)
        }
        if (keepMounted) {
            val alpha by animateFloatAsState(
                targetValue = if (open) 1f else 0f,
                animationSpec = if (reduceMotion) snap() else tween(if (open) AIEMotion.base else AIEMotion.fast),
                label = "collapsible",
            )
            val shown = open || alpha > 0f
            Box(
                Modifier
                    .fillMaxWidth()
                    .layout { measurable, constraints ->
                        val placeable = measurable.measure(constraints)
                        // Closed: composed but takes no space and is not placed (no draw, touch or focus).
                        if (shown) {
                            layout(placeable.width, placeable.height) { placeable.place(0, 0) }
                        } else {
                            layout(0, 0) {}
                        }
                    }
                    .graphicsLayer { this.alpha = alpha }
                    .then(if (open) Modifier else Modifier.clearAndSetSemantics {}),
            ) { content() }
        } else {
            AnimatedVisibility(
                visible = open,
                enter = if (reduceMotion) EnterTransition.None else fadeIn(tween(AIEMotion.base)),
                exit = if (reduceMotion) ExitTransition.None else fadeOut(tween(AIEMotion.fast)),
            ) { content() }
        }
    }
}
