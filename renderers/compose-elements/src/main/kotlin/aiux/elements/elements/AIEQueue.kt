package aiux.elements.elements

import aiux.elements.foundation.AIEEventHandler
import aiux.elements.icons.AIEIconName
import aiux.elements.model.AIEQueueData
import aiux.elements.model.AIEQueueItemData
import aiux.elements.model.AIEQueueItemStatus
import aiux.elements.primitives.AIETraceCollapsible
import aiux.elements.primitives.AIETraceLine
import aiux.elements.primitives.AIETraceStatus
import aiux.elements.theme.AIESpace
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.key
import androidx.compose.ui.Modifier

// Presentation: pure, no Compose.

data class AIEQueueItemPresentation(
    val icon: AIEIconName,
    val status: AIETraceStatus,
)

/** Icon and trace status for one item. `in_progress` runs only while the queue streams. */
fun aieQueueItemPresentation(status: AIEQueueItemStatus, streaming: Boolean): AIEQueueItemPresentation =
    when (status) {
        AIEQueueItemStatus.COMPLETED -> AIEQueueItemPresentation(AIEIconName.CircleCheck, AIETraceStatus.Done)
        AIEQueueItemStatus.IN_PROGRESS -> AIEQueueItemPresentation(
            AIEIconName.CircleDot,
            if (streaming) AIETraceStatus.Running else AIETraceStatus.Done,
        )
        AIEQueueItemStatus.PENDING -> AIEQueueItemPresentation(AIEIconName.Circle, AIETraceStatus.Done)
    }

data class AIEQueueSections(
    /** Pending and in-progress items, in order. */
    val todo: List<AIEQueueItemData>,
    val completed: List<AIEQueueItemData>,
)

/** Splits items into to-do and completed, keeping their order. */
fun aieQueueSections(items: List<AIEQueueItemData>): AIEQueueSections =
    AIEQueueSections(
        todo = items.filter { it.status != AIEQueueItemStatus.COMPLETED },
        completed = items.filter { it.status == AIEQueueItemStatus.COMPLETED },
    )

// Slot components.

/** The queue column. Place [AIEQueueSection]s inside. */
@Composable
fun AIEQueue(modifier: Modifier = Modifier, content: @Composable ColumnScope.() -> Unit) {
    Column(modifier, verticalArrangement = Arrangement.spacedBy(AIESpace.s3), content = content)
}

/**
 * A titled group of items, collapsible. Closed sections keep the reader's choice.
 * @param automaticOpen the to-do section opens by default; completed stays closed.
 */
@Composable
fun AIEQueueSection(
    title: String,
    icon: AIEIconName,
    modifier: Modifier = Modifier,
    automaticOpen: Boolean = false,
    content: @Composable ColumnScope.() -> Unit,
) {
    AIETraceCollapsible(
        title = title,
        icon = icon,
        automaticOpen = automaticOpen,
        modifier = modifier,
        content = content,
    )
}

/** One queued item. An item with a description expands to show it. */
@Composable
fun AIEQueueItem(
    title: String,
    icon: AIEIconName,
    status: AIETraceStatus = AIETraceStatus.Done,
    description: String? = null,
    modifier: Modifier = Modifier,
) {
    if (description.isNullOrEmpty()) {
        AIETraceLine(title = title, status = status, icon = icon, modifier = modifier)
    } else {
        AIETraceCollapsible(
            title = title,
            status = status,
            icon = icon,
            modifier = modifier,
        ) {
            Text(description)
        }
    }
}

@Composable
private fun ColumnScope.AIEQueueItems(items: List<AIEQueueItemData>, streaming: Boolean) {
    items.forEach { item ->
        key(item.id) {
            val presentation = aieQueueItemPresentation(item.status, streaming)
            AIEQueueItem(
                title = item.title,
                icon = presentation.icon,
                status = presentation.status,
                description = item.description,
            )
        }
    }
}

// Data view.

/** A to-do list and a completed list. Empty sections are not drawn. */
@Composable
fun AIEQueueView(
    data: AIEQueueData,
    onEvent: AIEEventHandler = {},
    modifier: Modifier = Modifier,
) {
    val streaming = data.streaming == true
    val sections = aieQueueSections(data.items)
    AIEQueue(modifier) {
        if (sections.todo.isNotEmpty()) {
            AIEQueueSection(
                title = "${sections.todo.size} to do",
                icon = AIEIconName.ListTodo,
                automaticOpen = true,
            ) {
                AIEQueueItems(sections.todo, streaming)
            }
        }
        if (sections.completed.isNotEmpty()) {
            AIEQueueSection(
                title = "${sections.completed.size} completed",
                icon = AIEIconName.ListChecks,
            ) {
                AIEQueueItems(sections.completed, streaming)
            }
        }
    }
}
