package aiux.elements.elements

import aiux.elements.icons.AIEIcon
import aiux.elements.icons.AIEIconName
import aiux.elements.model.AIEChainOfThoughtData
import aiux.elements.model.AIEStepStatus
import aiux.elements.primitives.AIEBadge
import aiux.elements.primitives.AIETraceCollapsible
import aiux.elements.primitives.AIETraceLine
import aiux.elements.primitives.AIETraceStatus
import aiux.elements.theme.AIE
import aiux.elements.theme.AIESpace
import aiux.elements.theme.AIEType
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.key
import androidx.compose.ui.Modifier

// Presentation: pure, no Compose.

data class AIEChainOfThoughtPresentation(
    val title: String,
    /** Running shimmers the trigger while the chain is still going. */
    val status: AIETraceStatus = AIETraceStatus.Done,
)

/** "Researching" while running, then "Researched in N steps". `data.title` replaces both. */
fun aieChainOfThoughtPresentation(data: AIEChainOfThoughtData): AIEChainOfThoughtPresentation {
    val running = data.running == true
    val count = data.steps.size
    val derived = if (running) {
        "Researching"
    } else {
        "Researched in $count ${if (count == 1) "step" else "steps"}"
    }
    return AIEChainOfThoughtPresentation(
        title = data.title ?: derived,
        status = if (running) AIETraceStatus.Running else AIETraceStatus.Done,
    )
}

/** Open while running, unless the wire sets `defaultOpen`. The reader's toggle wins. */
internal fun aieChainOfThoughtAutoOpen(data: AIEChainOfThoughtData): Boolean =
    data.defaultOpen ?: (data.running == true)

data class AIEChainOfThoughtStepPresentation(
    val icon: AIEIconName,
    val status: AIETraceStatus,
)

/** Icon and trace status per step. Complete steps carry no status. */
internal fun aieChainOfThoughtStepPresentation(status: AIEStepStatus): AIEChainOfThoughtStepPresentation =
    when (status) {
        AIEStepStatus.COMPLETE -> AIEChainOfThoughtStepPresentation(AIEIconName.CircleCheck, AIETraceStatus.Done)
        AIEStepStatus.RUNNING -> AIEChainOfThoughtStepPresentation(AIEIconName.CircleDot, AIETraceStatus.Running)
        AIEStepStatus.ERROR -> AIEChainOfThoughtStepPresentation(AIEIconName.CircleX, AIETraceStatus.Error)
        AIEStepStatus.PENDING -> AIEChainOfThoughtStepPresentation(AIEIconName.Circle, AIETraceStatus.Pending)
    }

// Slot components.

/**
 * A chain of thought as a closed-by-default trace row. Open while [autoOpen] until the reader toggles.
 * ```
 * AIEChainOfThought("Researched in 2 steps") { AIEChainOfThoughtSteps { AIEChainOfThoughtStep("Read the log") } }
 * ```
 */
@Composable
fun AIEChainOfThought(
    title: String,
    modifier: Modifier = Modifier,
    status: AIETraceStatus = AIETraceStatus.Done,
    autoOpen: Boolean = false,
    content: @Composable ColumnScope.() -> Unit,
) {
    AIETraceCollapsible(
        title = title,
        status = status,
        automaticOpen = autoOpen,
        modifier = modifier,
        content = content,
    )
}

/** The steps, spaced 12 apart. Place inside [AIEChainOfThought]. */
@Composable
fun AIEChainOfThoughtSteps(
    modifier: Modifier = Modifier,
    content: @Composable ColumnScope.() -> Unit,
) {
    Column(modifier, verticalArrangement = Arrangement.spacedBy(AIESpace.s3), content = content)
}

/** One step: a trace line, then its detail and result badges indented under the title. */
@Composable
fun AIEChainOfThoughtStep(
    title: String,
    modifier: Modifier = Modifier,
    status: AIEStepStatus = AIEStepStatus.PENDING,
    detail: String? = null,
    results: List<String>? = null,
) {
    val presentation = aieChainOfThoughtStepPresentation(status)
    val muted = AIE.colors.mutedForeground
    Column(modifier, verticalArrangement = Arrangement.spacedBy(AIESpace.s2)) {
        AIETraceLine(
            title = title,
            icon = { AIEIcon(presentation.icon) },
            status = presentation.status,
        )
        if (!detail.isNullOrEmpty()) {
            Text(
                detail,
                modifier = Modifier.padding(start = AIESpace.s6),
                color = muted,
                style = AIEType.sm,
            )
        }
        if (!results.isNullOrEmpty()) {
            ResultBadges(results)
        }
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun ResultBadges(results: List<String>) {
    FlowRow(
        modifier = Modifier.padding(start = AIESpace.s6),
        horizontalArrangement = Arrangement.spacedBy(AIESpace.s1),
        verticalArrangement = Arrangement.spacedBy(AIESpace.s1),
    ) {
        results.forEach { AIEBadge(it) }
    }
}

// Data view.

/** A chain of thought drawn from data. */
@Composable
fun AIEChainOfThoughtView(
    data: AIEChainOfThoughtData,
    modifier: Modifier = Modifier,
) {
    val presentation = aieChainOfThoughtPresentation(data)
    AIEChainOfThought(
        title = presentation.title,
        status = presentation.status,
        autoOpen = aieChainOfThoughtAutoOpen(data),
        modifier = modifier,
    ) {
        AIEChainOfThoughtSteps {
            data.steps.forEach { step ->
                key(step.id) {
                    AIEChainOfThoughtStep(
                        title = step.title,
                        status = step.status,
                        detail = step.detail,
                        results = step.results,
                    )
                }
            }
        }
    }
}
