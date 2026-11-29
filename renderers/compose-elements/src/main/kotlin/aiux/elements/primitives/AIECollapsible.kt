package aiux.elements.primitives

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.CubicBezierEasing
import androidx.compose.animation.core.FiniteAnimationSpec
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.snap
import androidx.compose.animation.core.tween
import androidx.compose.animation.expandVertically
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.shrinkVertically
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsFocusedAsState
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
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.focus.focusProperties
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.layout
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.collapse
import androidx.compose.ui.semantics.expand
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import aiux.elements.theme.AIE
import aiux.elements.theme.AIEMotionSettings
import aiux.elements.theme.AIERadius
import aiux.elements.theme.AIESize
import kotlin.math.roundToInt

/** Collapsible open and close curve: cubic-bezier(0, 0, 0.2, 1), ease-out. */
internal val AIECollapseEasing = CubicBezierEasing(0f, 0f, 0.2f, 1f)

/** Duration for one direction. Zero is instant, so it snaps rather than animating. */
internal fun aieCollapseDurationMs(open: Boolean, settings: AIEMotionSettings): Int =
    if (open) settings.collapseOpen else settings.collapseClose

internal fun <T> aieCollapseSpec(durationMs: Int): FiniteAnimationSpec<T> =
    if (durationMs <= 0) snap() else tween(durationMs, easing = AIECollapseEasing)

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
 * A trigger row that shows or hides [content]. Opening and closing animate height and opacity
 * (see [AIECollapsibleBody]); the content is clipped while it moves.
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
        AIECollapsibleBody(open = open, keepMounted = keepMounted, content = content)
    }
}

/**
 * The animated body of every collapsible. Opening grows the height from 0 and fades the content in
 * over `motion.collapseOpen`; closing reverses over `motion.collapseClose`, both ease-out.
 *
 * Content open on first composition appears without motion, and content that grows while open
 * resizes immediately. While closing it is clipped, non-focusable and hidden from accessibility and
 * touch, so the closing content cannot be pressed.
 */
@Composable
internal fun AIECollapsibleBody(
    open: Boolean,
    keepMounted: Boolean,
    content: @Composable () -> Unit,
) {
    val motion = AIE.motion
    if (keepMounted) {
        // One progress value drives both the revealed height and the opacity.
        val progress by animateFloatAsState(
            targetValue = if (open) 1f else 0f,
            animationSpec = aieCollapseSpec(aieCollapseDurationMs(open, motion)),
            label = "collapsible",
        )
        // A column, so callers may pass several children (a box would draw them on top of each other).
        Column(
            Modifier
                .fillMaxWidth()
                .layout { measurable, constraints ->
                    val placeable = measurable.measure(constraints)
                    // Closed and fully shrunk: composed but takes no space and is not placed.
                    if (open || progress > 0f) {
                        val height = (placeable.height * progress).roundToInt()
                        layout(placeable.width, height) { placeable.place(0, 0) }
                    } else {
                        layout(0, 0) {}
                    }
                }
                .clipToBounds()
                .graphicsLayer { alpha = progress }
                .aieClosedContent(open),
        ) { content() }
    } else {
        AnimatedVisibility(
            visible = open,
            enter = expandVertically(
                animationSpec = aieCollapseSpec(motion.collapseOpen),
                expandFrom = Alignment.Top,
            ) + fadeIn(aieCollapseSpec(motion.collapseOpen)),
            exit = shrinkVertically(
                animationSpec = aieCollapseSpec(motion.collapseClose),
                shrinkTowards = Alignment.Top,
            ) + fadeOut(aieCollapseSpec(motion.collapseClose)),
        ) {
            Column(Modifier.aieClosedContent(open)) { content() }
        }
    }
}

/** While closing, the content is not focusable, read, or touchable. */
private fun Modifier.aieClosedContent(open: Boolean): Modifier =
    if (open) {
        this
    } else {
        this
            .clearAndSetSemantics {}
            .focusProperties { canFocus = false }
            .pointerInput(Unit) {
                awaitPointerEventScope {
                    while (true) {
                        awaitPointerEvent(PointerEventPass.Initial).changes.forEach { it.consume() }
                    }
                }
            }
    }
