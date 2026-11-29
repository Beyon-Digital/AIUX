package aiux.elements.elements

import aiux.elements.foundation.AIEEventHandler
import aiux.elements.icons.AIEIconName
import aiux.elements.model.AIEConfirmationData
import aiux.elements.model.AIEConfirmationState
import aiux.elements.primitives.AIETraceLine
import aiux.elements.primitives.AIETraceStatus
import androidx.compose.runtime.Composable
import androidx.compose.runtime.key
import androidx.compose.ui.Modifier

// Presentation: pure, no Compose.

/** A resolved approval as one trace line. [running] while an approved call has no output yet. */
data class AIEConfirmationPresentation(
    val title: String,
    val approved: Boolean,
    val running: Boolean = false,
)

/**
 * The resolved trace line for an approval, or null while it is still asked. A missing `approved`
 * counts as approved, as it does on the web.
 */
fun aieConfirmationPresentation(data: AIEConfirmationData): AIEConfirmationPresentation? {
    val approved = data.approved != false
    return when (data.state) {
        AIEConfirmationState.APPROVAL_REQUESTED -> null
        AIEConfirmationState.APPROVAL_RESPONDED ->
            if (approved) AIEConfirmationPresentation(resolvedTitle(data, "Approved"), approved = true, running = true)
            else AIEConfirmationPresentation(resolvedTitle(data, "Denied"), approved = false)
        AIEConfirmationState.OUTPUT_AVAILABLE ->
            AIEConfirmationPresentation(resolvedTitle(data, if (approved) "Approved" else "Denied"), approved)
        AIEConfirmationState.OUTPUT_DENIED ->
            AIEConfirmationPresentation(resolvedTitle(data, "Denied"), approved = false)
    }
}

/** "<label>: <title>", where the label is `resolvedLabel` or the given default. */
private fun resolvedTitle(data: AIEConfirmationData, fallback: String): String {
    val label = data.resolvedLabel ?: fallback
    return if (data.title.isEmpty()) label else "$label: ${data.title}"
}

// Slot components.

/** A resolved approval as a single trace line: check when approved, cross when denied. */
@Composable
fun AIEConfirmationResult(
    presentation: AIEConfirmationPresentation,
    modifier: Modifier = Modifier,
) {
    AIETraceLine(
        title = presentation.title,
        status = if (presentation.running) AIETraceStatus.Running else AIETraceStatus.Done,
        icon = if (presentation.approved) AIEIconName.CircleCheck else AIEIconName.CircleX,
        modifier = modifier,
    )
}

// Data view.

/**
 * An approval request as Approve and Deny, or a resolved approval as one trace line.
 * Approve and Deny emit `aiux.approval.resolve`.
 */
@Composable
fun AIEConfirmationView(
    data: AIEConfirmationData,
    onEvent: AIEEventHandler = {},
    modifier: Modifier = Modifier,
) {
    key(data.id) {
        val resolved = aieConfirmationPresentation(data)
        if (resolved == null) {
            AIEToolApproval(
                approvalId = data.id,
                title = data.title,
                modifier = modifier,
                description = data.description,
                toolName = data.toolName,
                input = data.input,
                onEvent = onEvent,
            )
        } else {
            AIEConfirmationResult(resolved, modifier)
        }
    }
}
