package aiux.elements.elements

import aiux.elements.foundation.AIEEventHandler
import aiux.elements.icons.AIEIconName
import aiux.elements.model.AIETaskData
import aiux.elements.model.AIETaskItemIcon
import aiux.elements.model.AIEStepStatus
import aiux.elements.primitives.AIEBadge
import aiux.elements.primitives.AIEBadgeVariant
import aiux.elements.primitives.AIETraceCollapsible
import aiux.elements.primitives.AIETraceLine
import aiux.elements.primitives.AIETraceStatus
import aiux.elements.theme.AIESpace
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.key
import androidx.compose.ui.Modifier

// Presentation: pure, no Compose.

data class AIETaskPresentation(
    val title: String,
    val status: AIETraceStatus,
    /** Open while running or pending, unless the data says otherwise. */
    val autoOpen: Boolean,
)

/** Title, trace status and default open state for a task list. */
fun aieTaskPresentation(data: AIETaskData): AIETaskPresentation =
    AIETaskPresentation(
        title = data.title,
        status = aieStepTraceStatus(data.status),
        autoOpen = data.defaultOpen
            ?: (data.status == AIEStepStatus.RUNNING || data.status == AIEStepStatus.PENDING),
    )

/** Icon for a task item. `none` and an absent icon draw no icon. */
internal fun aieTaskItemIcon(icon: AIETaskItemIcon?): AIEIconName? = when (icon) {
    null, AIETaskItemIcon.NONE -> null
    AIETaskItemIcon.SEARCH -> AIEIconName.Search
    AIETaskItemIcon.FILE -> AIEIconName.FileText
}

// Slot components.

/**
 * A task list trace. Place [AIETaskItem]s inside.
 * @param automaticOpen open state until the reader toggles; their choice wins afterwards.
 */
@Composable
fun AIETask(
    title: String,
    modifier: Modifier = Modifier,
    status: AIETraceStatus = AIETraceStatus.Done,
    automaticOpen: Boolean = false,
    content: @Composable ColumnScope.() -> Unit = {},
) {
    AIETraceCollapsible(
        title = title,
        status = status,
        automaticOpen = automaticOpen,
        modifier = modifier,
        content = content,
    )
}

/** One item line, with its files as outline badges beneath it. Place inside [AIETask]. */
@Composable
fun AIETaskItem(
    title: String,
    status: AIETraceStatus = AIETraceStatus.Done,
    icon: AIEIconName? = null,
    files: List<String> = emptyList(),
    modifier: Modifier = Modifier,
) {
    Column(modifier, verticalArrangement = Arrangement.spacedBy(AIESpace.s1)) {
        AIETraceLine(title = title, status = status, icon = icon)
        if (files.isNotEmpty()) {
            AIEBadgeRow(
                labels = files,
                // Files sit under the title, past the icon, as in the web twin.
                modifier = if (icon != null) Modifier.padding(start = AIESpace.s6) else Modifier,
            )
        }
    }
}

/** Wrapping row of outline badges, used for file names and tool names. */
@OptIn(ExperimentalLayoutApi::class)
@Composable
internal fun AIEBadgeRow(labels: List<String>, modifier: Modifier = Modifier) {
    FlowRow(
        modifier = modifier,
        horizontalArrangement = Arrangement.spacedBy(AIESpace.s1),
        verticalArrangement = Arrangement.spacedBy(AIESpace.s1),
    ) {
        labels.forEach { label ->
            AIEBadge(text = label, variant = AIEBadgeVariant.Outline)
        }
    }
}

// Data view.

/** A task list drawn from data. Open while it runs; the reader's toggle wins. */
@Composable
fun AIETaskView(
    data: AIETaskData,
    onEvent: AIEEventHandler = {},
    modifier: Modifier = Modifier,
) {
    val presentation = aieTaskPresentation(data)
    AIETask(
        title = presentation.title,
        status = presentation.status,
        automaticOpen = presentation.autoOpen,
        modifier = modifier,
    ) {
        data.items.forEach { item ->
            key(item.id) {
                AIETaskItem(
                    title = item.title,
                    status = aieStepTraceStatus(item.status),
                    icon = aieTaskItemIcon(item.icon),
                    files = item.files.orEmpty(),
                )
            }
        }
    }
}
