package aiux.elements.scroller

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.EnterTransition
import androidx.compose.animation.ExitTransition
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.scaleOut
import androidx.compose.foundation.LocalIndication
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.indication
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsFocusedAsState
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.layout.layout
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import aiux.elements.foundation.rememberReduceMotion
import aiux.elements.icons.AIEIcon
import aiux.elements.icons.AIEIconName
import aiux.elements.theme.AIE
import aiux.elements.theme.AIEMotion
import aiux.elements.theme.AIESize
import aiux.elements.theme.AIESpace

private const val SpacerKey = "aiux.elements.scroller.spacer"
private val RowGap = AIESpace.s6

/**
 * A message list that keeps the reader's place.
 *
 * With [autoScroll] it follows new content while the reader is at the end; scrolling away
 * releases it, and returning or pressing "Scroll to end" resumes. A newly appended row matching
 * [isAnchor] settles [previousItemPeek] below the top, and following takes over once the content
 * under it fills the viewport. Prepending rows leaves the visible row where it is.
 *
 * Give it a bounded height. As with `LazyColumn`, [key] must return unique, stable values that
 * can be stored in a `Bundle`.
 */
@Composable
fun <T> AIEMessageScroller(
    items: List<T>,
    key: (T) -> Any,
    modifier: Modifier = Modifier,
    autoScroll: Boolean = false,
    defaultPosition: AIEScrollPosition = AIEScrollPosition.End,
    previousItemPeek: Dp = AIESize.scrollPeek,
    isAnchor: (T) -> Boolean = { false },
    state: AIEMessageScrollerState = rememberAIEMessageScrollerState(),
    row: @Composable (T) -> Unit,
) {
    val reduceMotion = rememberReduceMotion()
    with(LocalDensity.current) {
        state.configure(
            autoScroll = autoScroll,
            reduceMotion = reduceMotion,
            peekPx = previousItemPeek.roundToPx(),
            edgePx = AIESize.scrollEdge.roundToPx(),
            gapPx = RowGap.roundToPx(),
        )
    }
    state.submit(items.map(key), items.map(isAnchor), defaultPosition)
    SideEffect { state.settle() }
    LaunchedEffect(state) { state.observe() }

    Box(modifier) {
        LazyColumn(state = state.list, modifier = Modifier.fillMaxSize()) {
            itemsIndexed(items, key = { _, item -> key(item) }) { index, item ->
                val rowKey = key(item)
                // The gap trails each row, so prepending never changes a visible row's height.
                Box(
                    Modifier
                        .fillMaxWidth()
                        .padding(bottom = if (index < items.lastIndex) RowGap else 0.dp)
                        .layout { measurable, constraints ->
                            val placeable = measurable.measure(constraints)
                            state.onRowMeasured(rowKey, placeable.height)
                            layout(placeable.width, placeable.height) { placeable.placeRelative(0, 0) }
                        },
                ) { row(item) }
            }
            if (items.isNotEmpty()) {
                item(key = SpacerKey, contentType = SpacerKey) {
                    val viewport = Modifier.fillParentMaxHeight()
                    Spacer(
                        if (state.spacerPx == FillSpacer) {
                            viewport
                        } else {
                            Modifier.layout { _, constraints ->
                                layout(constraints.minWidth, state.spacerPx.coerceAtLeast(0)) {}
                            }
                        },
                    )
                }
            }
        }
        ScrollToEndButton(
            state = state,
            reduceMotion = reduceMotion,
            modifier = Modifier.align(Alignment.BottomCenter).padding(bottom = AIESpace.s2),
        )
    }
}

@Composable
private fun ScrollToEndButton(state: AIEMessageScrollerState, reduceMotion: Boolean, modifier: Modifier) {
    val spec = tween<Float>(AIEMotion.base)
    AnimatedVisibility(
        visible = state.showScrollToEnd,
        modifier = modifier,
        enter = if (reduceMotion) EnterTransition.None else fadeIn(spec) + scaleIn(spec, initialScale = 0.8f),
        exit = if (reduceMotion) ExitTransition.None else fadeOut(spec) + scaleOut(spec, targetScale = 0.8f),
    ) {
        val interaction = remember { MutableInteractionSource() }
        val focused by interaction.collectIsFocusedAsState()
        // 48 dp touch target around the 40 dp circle.
        Box(
            Modifier
                .size(AIESpace.s12)
                .clickable(interaction, indication = null, role = Role.Button, onClick = state::scrollToEnd)
                .semantics { contentDescription = "Scroll to end" },
            contentAlignment = Alignment.Center,
        ) {
            Box(
                Modifier
                    .size(AIESize.control)
                    .clip(CircleShape)
                    .background(AIE.colors.background)
                    .indication(interaction, LocalIndication.current)
                    .border(
                        width = if (focused) 2.dp else 1.dp,
                        color = if (focused) AIE.colors.ring else AIE.colors.border,
                        shape = CircleShape,
                    ),
                contentAlignment = Alignment.Center,
            ) {
                AIEIcon(AIEIconName.ArrowDown, tint = AIE.colors.foreground)
            }
        }
    }
}
