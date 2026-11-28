package aiux.compose.components

import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import aiux.compose.AIUXElementTheme
import aiux.compose.mapping.aiuxConfirmationPart
import aiux.compose.model.AIUXAction
import aiux.compose.model.AIUXApproval
import aiux.elements.elements.AIEChatPart

/**
 * Approval request (plan §23), drawn by the confirmation element: `requested`
 * offers Deny and Approve, which emit `aiux.approval.resolve`
 * `{approvalId, decision}`; resolved approvals are one status line and never
 * re-offer execution.
 */
@Composable
fun AIApproval(
    approval: AIUXApproval,
    modifier: Modifier = Modifier,
    onAction: (AIUXAction) -> Unit = {},
) {
    AIUXElementTheme {
        AIEChatPart(aiuxConfirmationPart(approval), modifier, onEvent = { onAction(it.toAction()) })
    }
}
