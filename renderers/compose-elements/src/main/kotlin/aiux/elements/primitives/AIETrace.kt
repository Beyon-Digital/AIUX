package aiux.elements.primitives

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.snap
import androidx.compose.animation.core.tween
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.ProvideTextStyle
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import aiux.elements.foundation.rememberReduceMotion
import aiux.elements.icons.AIEIcon
import aiux.elements.icons.AIEIconName
import aiux.elements.theme.AIE
import aiux.elements.theme.AIEMotion
import aiux.elements.theme.AIESize
import aiux.elements.theme.AIESpace
import aiux.elements.theme.AIEType

/** Done is the plain state. Running shimmers, Error is destructive, Pending is dimmed. */
enum class AIETraceStatus { Done, Running, Error, Pending }

/** Spoken status, so state is never carried by colour or motion alone. */
internal fun aieTraceStatusLabel(status: AIETraceStatus): String? = when (status) {
    AIETraceStatus.Done -> null
    AIETraceStatus.Running -> "running"
    AIETraceStatus.Error -> "failed"
    AIETraceStatus.Pending -> "pending"
}

// SPEC: content rail inset 7, 1 px border, then 16 padding.
private val RailInset = 7.dp
private val RailWidth = 1.dp

/**
 * Column of trace lines and collapsibles.
 * ```
 * AIETrace {
 *     AIETraceLine("Read config", icon = AIEIconName.FileText, description = "1s")
 *     AIETraceCollapsible("Thinking", AIETraceStatus.Running, icon = { AIESpinner() }, automaticOpen = true) {
 *         Text("Details")
 *     }
 * }
 * ```
 */
@Composable
fun AIETrace(modifier: Modifier = Modifier, content: @Composable ColumnScope.() -> Unit) {
    Column(modifier, verticalArrangement = Arrangement.spacedBy(AIESpace.s2), content = content)
}

/** One line: 16 dp icon, title (one line), description (never truncated). */
@Composable
fun AIETraceLine(
    title: String,
    status: AIETraceStatus = AIETraceStatus.Done,
    icon: AIEIconName? = null,
    description: String? = null,
    modifier: Modifier = Modifier,
) {
    TraceRow(title, status, icon.asSlot(), description, modifier.plainLineHeight().semantics(mergeDescendants = true) {})
}

/** [AIETraceLine] with a custom 16 dp icon, such as `icon = { AIESpinner() }`. */
@Composable
fun AIETraceLine(
    title: String,
    icon: @Composable () -> Unit,
    status: AIETraceStatus = AIETraceStatus.Done,
    description: String? = null,
    modifier: Modifier = Modifier,
) {
    TraceRow(title, status, icon, description, modifier.plainLineHeight().semantics(mergeDescendants = true) {})
}

// Plain lines sit at the same 32 dp rhythm as collapsible triggers (40 dp), so the column reads evenly.
private fun Modifier.plainLineHeight(): Modifier = heightIn(min = AIESpace.s8)

/**
 * A trace line that expands to show [content]. Open = the reader's choice, else [defaultOpen],
 * else [automaticOpen] (which may change over time, e.g. `automaticOpen = streaming`).
 *
 * @param keepMounted keep content composed while closed, preserving nested state.
 * @param trailing separate actions beside the trigger.
 */
@Composable
fun AIETraceCollapsible(
    title: String,
    status: AIETraceStatus = AIETraceStatus.Done,
    icon: AIEIconName? = null,
    description: String? = null,
    automaticOpen: Boolean = false,
    defaultOpen: Boolean? = null,
    keepMounted: Boolean = false,
    modifier: Modifier = Modifier,
    trailing: (@Composable RowScope.() -> Unit)? = null,
    content: @Composable ColumnScope.() -> Unit,
) {
    TraceDisclosure(
        title, status, icon.asSlot(), description, automaticOpen, defaultOpen,
        keepMounted, modifier, trailing, content,
    )
}

/** [AIETraceCollapsible] with a custom 16 dp icon. */
@Composable
fun AIETraceCollapsible(
    title: String,
    icon: @Composable () -> Unit,
    status: AIETraceStatus = AIETraceStatus.Done,
    description: String? = null,
    automaticOpen: Boolean = false,
    defaultOpen: Boolean? = null,
    keepMounted: Boolean = false,
    modifier: Modifier = Modifier,
    trailing: (@Composable RowScope.() -> Unit)? = null,
    content: @Composable ColumnScope.() -> Unit,
) {
    TraceDisclosure(
        title, status, icon, description, automaticOpen, defaultOpen,
        keepMounted, modifier, trailing, content,
    )
}

private fun AIEIconName?.asSlot(): (@Composable () -> Unit)? =
    this?.let { name -> { AIEIcon(name) } }

@Composable
private fun TraceDisclosure(
    title: String,
    status: AIETraceStatus,
    icon: (@Composable () -> Unit)?,
    description: String?,
    automaticOpen: Boolean,
    defaultOpen: Boolean?,
    keepMounted: Boolean,
    modifier: Modifier,
    trailing: (@Composable RowScope.() -> Unit)?,
    content: @Composable ColumnScope.() -> Unit,
) {
    val state = rememberAIEOpenState()
    val open = state.isOpen(automatic = defaultOpen ?: automaticOpen)
    val rtl = LocalLayoutDirection.current == LayoutDirection.Rtl
    val angle by animateFloatAsState(
        targetValue = if (open) 90f else 0f,
        animationSpec = if (rememberReduceMotion()) snap() else tween(AIEMotion.base),
        label = "chevron",
    )
    val muted = AIE.colors.mutedForeground
    val border = AIE.colors.border
    AIECollapsible(
        open = open,
        onOpenChange = state::choose,
        modifier = modifier,
        keepMounted = keepMounted,
        trailing = trailing,
        trigger = {
            TraceRow(title, status, icon, description, Modifier.weight(1f, fill = false))
            AIEIcon(
                AIEIconName.ChevronRight,
                Modifier
                    .padding(start = AIESpace.s2)
                    .graphicsLayer {
                        // Mirrored in right-to-left, still ending up pointing down.
                        scaleX = if (rtl) -1f else 1f
                        rotationZ = if (rtl) -angle else angle
                    },
                tint = muted,
            )
        },
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .padding(start = RailInset, top = AIESpace.s2, bottom = AIESpace.s1)
                .drawBehind {
                    val stroke = RailWidth.toPx()
                    val x = if (layoutDirection == LayoutDirection.Rtl) size.width - stroke / 2 else stroke / 2
                    drawLine(border, Offset(x, 0f), Offset(x, size.height), stroke)
                }
                .padding(start = RailWidth + AIESpace.s4),
            verticalArrangement = Arrangement.spacedBy(AIESpace.s2),
        ) {
            CompositionLocalProvider(LocalContentColor provides muted) {
                ProvideTextStyle(AIEType.sm) { content() }
            }
        }
    }
}

@Composable
private fun TraceRow(
    title: String,
    status: AIETraceStatus,
    icon: (@Composable () -> Unit)?,
    description: String?,
    modifier: Modifier,
) {
    val muted = AIE.colors.mutedForeground
    val color = if (status == AIETraceStatus.Error) AIE.colors.destructive else muted
    val spoken = aieTraceStatusLabel(status)
    Row(
        modifier = modifier.alpha(if (status == AIETraceStatus.Pending) 0.6f else 1f),
        horizontalArrangement = Arrangement.spacedBy(AIESpace.s2),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        CompositionLocalProvider(LocalContentColor provides color) {
            if (icon != null) {
                Box(Modifier.size(AIESize.icon), contentAlignment = Alignment.Center) { icon() }
            }
            Text(
                title,
                // The weighted title gives way so the description keeps its full width.
                modifier = Modifier
                    .weight(1f, fill = false)
                    .then(
                        if (spoken != null) {
                            Modifier.semantics { contentDescription = "$title, $spoken" }
                        } else {
                            Modifier
                        },
                    )
                    .aieShimmer(status == AIETraceStatus.Running),
                color = color,
                style = AIEType.sm,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
            )
            if (description != null) {
                Text(
                    description,
                    color = muted,
                    style = AIEType.sm.copy(fontFeatureSettings = "tnum"),
                )
            }
        }
    }
}
