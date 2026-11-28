package aiux.elements.primitives

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.BottomSheetDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.ProvideTextStyle
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.paneTitle
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.IntRect
import androidx.compose.ui.unit.IntSize
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Popup
import androidx.compose.ui.window.PopupPositionProvider
import androidx.compose.ui.window.PopupProperties
import aiux.elements.theme.AIE
import aiux.elements.theme.AIERadius
import aiux.elements.theme.AIESpace
import aiux.elements.theme.AIEType

private const val CompactWidthDp = 600

/** Compact windows show a bottom sheet instead of an anchored popup. */
fun aieIsCompactWidth(widthDp: Int): Boolean = widthDp < CompactWidthDp

/**
 * Below the anchor and aligned to its start edge. Flips above when only that side fits, and always
 * stays inside the window.
 */
fun aiePopoverOffset(anchor: IntRect, window: IntSize, content: IntSize, rtl: Boolean, gap: Int): IntOffset {
    val x = if (rtl) anchor.right - content.width else anchor.left
    val below = anchor.bottom + gap
    val above = anchor.top - gap - content.height
    val y = if (below + content.height > window.height && above >= 0) above else below
    return IntOffset(
        x.coerceIn(0, (window.width - content.width).coerceAtLeast(0)),
        y.coerceIn(0, (window.height - content.height).coerceAtLeast(0)),
    )
}

/**
 * Details opened from a trigger: a popup on wide windows, a modal bottom sheet below 600 dp.
 * Back and outside taps dismiss it. [content] is laid out in a scrolling column, gap 8.
 *
 * ```
 * AIEPopover(
 *     trigger = { open -> AIEButton(onClick = open, size = AIEButtonSize.Sm) { Text("42% context") } },
 * ) { Text("Context") }
 * ```
 * @param width popup width; the sheet is always full width.
 * @param title announced by TalkBack when the overlay appears.
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun AIEPopover(
    trigger: @Composable (open: () -> Unit) -> Unit,
    modifier: Modifier = Modifier,
    width: Dp = AIESpace.s16 * 4,
    title: String? = null,
    content: @Composable ColumnScope.() -> Unit,
) {
    var open by rememberSaveable { mutableStateOf(false) }
    val configuration = LocalConfiguration.current
    val colors = AIE.colors
    val pane = if (title != null) Modifier.semantics { paneTitle = title } else Modifier

    Box(modifier) {
        trigger { open = true }
        if (!open) return@Box

        if (aieIsCompactWidth(configuration.screenWidthDp)) {
            ModalBottomSheet(
                onDismissRequest = { open = false },
                sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
                containerColor = colors.popover,
                contentColor = colors.popoverForeground,
                tonalElevation = 0.dp,
                dragHandle = { BottomSheetDefaults.DragHandle(color = colors.mutedForeground) },
            ) {
                AIEPopoverBody(
                    pane
                        .fillMaxWidth()
                        .verticalScroll(rememberScrollState())
                        .padding(start = AIESpace.s4, end = AIESpace.s4, bottom = AIESpace.s4),
                    content,
                )
            }
        } else {
            val gap = with(LocalDensity.current) { AIESpace.s1.roundToPx() }
            val position = remember(gap) {
                object : PopupPositionProvider {
                    override fun calculatePosition(
                        anchorBounds: IntRect,
                        windowSize: IntSize,
                        layoutDirection: LayoutDirection,
                        popupContentSize: IntSize,
                    ): IntOffset = aiePopoverOffset(
                        anchorBounds,
                        windowSize,
                        popupContentSize,
                        layoutDirection == LayoutDirection.Rtl,
                        gap,
                    )
                }
            }
            val shape = RoundedCornerShape(AIERadius.lg)
            Popup(
                popupPositionProvider = position,
                onDismissRequest = { open = false },
                properties = PopupProperties(focusable = true),
            ) {
                AIEPopoverBody(
                    pane
                        // Room for the shadow inside the popup window.
                        .padding(AIESpace.s1)
                        .width(width)
                        .heightIn(max = configuration.screenHeightDp.dp / 2)
                        .shadow(AIESpace.s1, shape)
                        .background(colors.popover, shape)
                        .border(1.dp, colors.border, shape)
                        .verticalScroll(rememberScrollState())
                        .padding(AIESpace.s4),
                    content,
                )
            }
        }
    }
}

@Composable
private fun AIEPopoverBody(modifier: Modifier, content: @Composable ColumnScope.() -> Unit) {
    CompositionLocalProvider(LocalContentColor provides AIE.colors.popoverForeground) {
        ProvideTextStyle(AIEType.sm) {
            Column(
                modifier = modifier,
                verticalArrangement = Arrangement.spacedBy(AIESpace.s2),
                content = content,
            )
        }
    }
}
