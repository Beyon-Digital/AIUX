package aiux.elements.elements

import aiux.elements.code.AIECodeBlock
import aiux.elements.code.AIECodeBlockSize
import aiux.elements.foundation.AIEEventHandler
import aiux.elements.icons.AIEIconName
import aiux.elements.model.AIESubagentCallData
import aiux.elements.model.AIESubagentData
import aiux.elements.model.AIEStepStatus
import aiux.elements.primitives.AIEBadge
import aiux.elements.primitives.AIEBadgeVariant
import aiux.elements.primitives.AIETrace
import aiux.elements.primitives.AIETraceCollapsible
import aiux.elements.primitives.AIETraceLine
import aiux.elements.primitives.AIETraceStatus
import aiux.elements.theme.AIE
import aiux.elements.theme.AIEType
import androidx.compose.foundation.layout.RowScope
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.key
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import androidx.compose.foundation.layout.ColumnScope

// SPEC: code blocks scroll beyond 256.
private val SubagentOutputMaxHeight = 256.dp

// Presentation: pure, no Compose.

data class AIESubagentPresentation(
    val title: String,
    val status: AIETraceStatus,
    /** "48s" or "1m 5s", when the run has a duration. */
    val description: String? = null,
)

/** Title and trace status for a subagent run. Unknown statuses read as pending. */
fun aieSubagentPresentation(data: AIESubagentData): AIESubagentPresentation {
    val name = data.name
    val description = data.durationMs?.let(::aieFormatDuration)
    return when (data.status) {
        AIEStepStatus.COMPLETE -> AIESubagentPresentation("Ran the $name agent", AIETraceStatus.Done, description)
        AIEStepStatus.ERROR -> AIESubagentPresentation(
            "Failed to run the $name agent",
            AIETraceStatus.Error,
            description,
        )
        AIEStepStatus.RUNNING -> AIESubagentPresentation("Running the $name agent", AIETraceStatus.Running, description)
        AIEStepStatus.PENDING -> AIESubagentPresentation("Running the $name agent", AIETraceStatus.Pending, description)
    }
}

/** Whole seconds, rounded to nearest, then "Ns" or "Nm Ns". Negative durations read as zero. */
internal fun aieFormatDuration(ms: Long): String {
    val total = (maxOf(0L, ms) + 500L) / 1000L
    val minutes = total / 60L
    val seconds = total % 60L
    return if (minutes > 0L) "${minutes}m ${seconds}s" else "${seconds}s"
}

// Slot components.

/**
 * A subagent run. Closed until the reader opens it.
 * @param model shown as a secondary badge. It sits in the trailing slot, beside the trigger.
 * @param automaticOpen open state until the reader toggles; their choice wins afterwards.
 */
@Composable
fun AIESubagent(
    title: String,
    modifier: Modifier = Modifier,
    status: AIETraceStatus = AIETraceStatus.Done,
    description: String? = null,
    model: String? = null,
    automaticOpen: Boolean = false,
    content: @Composable ColumnScope.() -> Unit = {},
) {
    val modelBadge: (@Composable RowScope.() -> Unit)? =
        if (model.isNullOrEmpty()) null else { { AIEBadge(text = model, variant = AIEBadgeVariant.Secondary) } }
    AIETraceCollapsible(
        title = title,
        status = status,
        icon = AIEIconName.Bot,
        description = description,
        automaticOpen = automaticOpen,
        modifier = modifier,
        trailing = modelBadge,
        content = content,
    )
}

/** Tool names as outline badges. Draws nothing when empty. */
@Composable
fun AIESubagentTools(tools: List<String>, modifier: Modifier = Modifier) {
    if (tools.isNotEmpty()) AIEBadgeRow(labels = tools, modifier = modifier)
}

/** The nested trace of the calls the subagent made. Draws nothing when empty. */
@Composable
fun AIESubagentCalls(calls: List<AIESubagentCallData>, modifier: Modifier = Modifier) {
    if (calls.isEmpty()) return
    AIETrace(modifier) {
        calls.forEach { call ->
            key(call.id) {
                AIETraceLine(
                    title = call.title,
                    status = aieStepTraceStatus(call.status),
                    icon = aieStepIcon(call.status),
                )
            }
        }
    }
}

/** The output as a read-only, copyable block. */
@Composable
fun AIESubagentOutput(output: String, modifier: Modifier = Modifier) {
    AIECodeBlock(
        code = output,
        language = "text",
        modifier = modifier,
        title = "Output",
        wrap = true,
        size = AIECodeBlockSize.Sm,
        maxHeight = SubagentOutputMaxHeight,
    )
}

// Data view.

/** A subagent run drawn from data. Closed until the reader expands it. */
@Composable
fun AIESubagentView(
    data: AIESubagentData,
    onEvent: AIEEventHandler = {},
    modifier: Modifier = Modifier,
) {
    val presentation = aieSubagentPresentation(data)
    AIESubagent(
        title = presentation.title,
        status = presentation.status,
        description = presentation.description,
        model = data.model,
        automaticOpen = data.defaultOpen == true,
        modifier = modifier,
    ) {
        val task = data.task
        if (!task.isNullOrEmpty()) {
            Text(task, color = AIE.colors.mutedForeground, style = AIEType.sm)
        }
        AIESubagentTools(data.tools.orEmpty())
        AIESubagentCalls(data.calls.orEmpty())
        val output = data.output
        if (!output.isNullOrEmpty()) {
            AIESubagentOutput(output)
        }
    }
}
