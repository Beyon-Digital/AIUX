package aiux.compose.components

import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import aiux.compose.AIUXElementTheme
import aiux.compose.mapping.aiuxApprovalPart
import aiux.compose.model.AIUXAction
import aiux.compose.model.AIUXApproval
import aiux.compose.model.AIUXTool
import aiux.elements.elements.AIEChatPart

/**
 * Approval request (plan §23), drawn by the confirmation element: `requested`
 * offers Deny and Approve, which emit `aiux.approval.resolve`
 * `{approvalId, decision}`; resolved approvals are one status line and never
 * re-offer execution.
 *
 * @param tool the call the approval gates. A pending request then names it and shows its input.
 */
@Composable
fun AIApproval(
    approval: AIUXApproval,
    modifier: Modifier = Modifier,
    tool: AIUXTool? = null,
    onAction: (AIUXAction) -> Unit = {},
) {
    AIUXElementTheme {
        AIEChatPart(aiuxApprovalPart(approval, tool), modifier, onEvent = { onAction(it.toAction()) })
    }
}
