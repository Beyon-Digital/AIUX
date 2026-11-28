package aiux.elements.elements

import aiux.elements.foundation.AIEEventHandler
import aiux.elements.icons.AIEIconName
import aiux.elements.model.AIEPlanData
import aiux.elements.model.AIEStepStatus
import aiux.elements.primitives.AIETraceCollapsible
import aiux.elements.primitives.AIETraceLine
import aiux.elements.primitives.AIETraceStatus
import aiux.elements.theme.AIE
import aiux.elements.theme.AIESpace
import aiux.elements.theme.AIEType
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.key
import androidx.compose.ui.Modifier

// Presentation: pure, no Compose.

data class AIEPlanPresentation(
    val title: String,
    val description: String,
    /** Running while the plan streams; Done once it settles. */
    val status: AIETraceStatus = AIETraceStatus.Done,
)

/** Title, progress and trace status for a plan. */
fun aiePlanPresentation(data: AIEPlanData): AIEPlanPresentation {
    val total = data.steps.size
    val done = data.steps.count { it.status == AIEStepStatus.COMPLETE }
    return AIEPlanPresentation(
        title = "Plan: ${data.title}",
        description = "$done of $total done",
        status = if (data.streaming == true) AIETraceStatus.Running else AIETraceStatus.Done,
    )
}

/** Trace status for a step, shared by plan steps, task items and subagent calls. */
internal fun aieStepTraceStatus(status: AIEStepStatus): AIETraceStatus = when (status) {
    AIEStepStatus.COMPLETE -> AIETraceStatus.Done
    AIEStepStatus.RUNNING -> AIETraceStatus.Running
    AIEStepStatus.ERROR -> AIETraceStatus.Error
    AIEStepStatus.PENDING -> AIETraceStatus.Pending
}

/** Icon for a step, shared by plan steps and subagent calls. */
internal fun aieStepIcon(status: AIEStepStatus): AIEIconName = when (status) {
    AIEStepStatus.COMPLETE -> AIEIconName.CircleCheck
    AIEStepStatus.RUNNING -> AIEIconName.CircleDot
    AIEStepStatus.ERROR -> AIEIconName.CircleX
    AIEStepStatus.PENDING -> AIEIconName.Circle
}

// Slot components.

/**
 * A plan trace, open by default. Place [AIEPlanStep]s inside.
 * ```
 * AIEPlan("Plan: Migrate", status = AIETraceStatus.Running, description = "1 of 3 done") {
 *     AIEPlanStep("Add the secret", AIEStepStatus.COMPLETE)
 * }
 * ```
 * @param automaticOpen open state until the reader toggles; their choice wins afterwards.
 */
@Composable
fun AIEPlan(
    title: String,
    modifier: Modifier = Modifier,
    status: AIETraceStatus = AIETraceStatus.Done,
    description: String? = null,
    automaticOpen: Boolean = true,
    content: @Composable ColumnScope.() -> Unit = {},
) {
    AIETraceCollapsible(
        title = title,
        status = status,
        icon = AIEIconName.Route,
        description = description,
        automaticOpen = automaticOpen,
        modifier = modifier,
        content = content,
    )
}

/** One step: a line with its icon, and the detail indented beneath it. Place inside [AIEPlan]. */
@Composable
fun AIEPlanStep(
    title: String,
    status: AIEStepStatus,
    modifier: Modifier = Modifier,
    detail: String? = null,
) {
    Column(modifier, verticalArrangement = Arrangement.spacedBy(AIESpace.s1)) {
        AIETraceLine(
            title = title,
            status = aieStepTraceStatus(status),
            icon = aieStepIcon(status),
        )
        if (!detail.isNullOrEmpty()) {
            Text(
                detail,
                modifier = Modifier.padding(start = AIESpace.s6),
                color = AIE.colors.mutedForeground,
                style = AIEType.sm,
            )
        }
    }
}

// Data view.

/**
 * A plan drawn from data. Open by default; the reader's toggle wins.
 * Plans carry no actions, so [onEvent] is unused and kept for the shared view signature.
 */
@Composable
fun AIEPlanView(
    data: AIEPlanData,
    onEvent: AIEEventHandler = {},
    modifier: Modifier = Modifier,
) {
    val presentation = aiePlanPresentation(data)
    AIEPlan(
        title = presentation.title,
        status = presentation.status,
        description = presentation.description,
        automaticOpen = data.defaultOpen ?: true,
        modifier = modifier,
    ) {
        val summary = data.description
        if (!summary.isNullOrEmpty()) {
            Text(summary, color = AIE.colors.mutedForeground, style = AIEType.sm)
        }
        data.steps.forEach { step ->
            key(step.id) {
                AIEPlanStep(title = step.title, status = step.status, detail = step.detail)
            }
        }
    }
}
