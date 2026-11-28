package aiux.compose.components

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.key
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import aiux.compose.mapping.AIUXChatData
import aiux.compose.mapping.aiuxChatPartKey
import aiux.compose.mapping.partGroups
import aiux.compose.mapping.visible
import aiux.compose.model.AIRole
import aiux.compose.model.AIUXAction
import aiux.compose.model.AIUXActions
import aiux.compose.model.AIUXMessage
import aiux.compose.model.AIUXSnapshot
import aiux.elements.elements.AIEChatPart
import aiux.elements.elements.AIEChatThinking
import aiux.elements.elements.AIEMessage
import aiux.elements.elements.AIEMessageAttachments
import aiux.elements.elements.AIEMessageError
import aiux.elements.foundation.AIEEvent
import aiux.elements.model.AIEChatMessageData
import aiux.elements.model.AIEChatPartData
import aiux.elements.model.AIEMessageRole
import aiux.elements.model.AIESourceData
import aiux.elements.model.partId
import aiux.elements.primitives.AIETrace
import aiux.elements.theme.AIE
import aiux.elements.theme.AIEType
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonObject

/** Element events are AIUX actions: same ids, same payloads (design/actions.json). */
internal fun AIEEvent.toAction(): AIUXAction = AIUXAction(action, payload)

/**
 * An action raised by a part of the message [messageId], with `messageId` and `partId` added.
 * Activity outside every message (an empty id) is left as it is.
 */
internal fun AIUXAction.fromPart(messageId: String, partId: String?): AIUXAction =
    if (messageId.isEmpty()) this else AIEEvent(id, payload).fromPart(messageId, partId).toAction()

private fun idAction(action: String, field: String, id: String) =
    AIUXAction(action, buildJsonObject { put(field, JsonPrimitive(id)) })

/**
 * One mapped message: attachments, then its parts in order with neighbouring trace parts in a
 * shared column, drawn by their element or by the protocol renderer behind a placeholder.
 */
@Composable
internal fun AIUXChatMessage(
    message: AIEChatMessageData,
    data: AIUXChatData,
    snapshot: AIUXSnapshot,
    modifier: Modifier = Modifier,
    thinking: Boolean = false,
    onAction: (AIUXAction) -> Unit = {},
) {
    val parts = message.parts.orEmpty()
    // Targets of the `aiux-cite:` links in the text.
    val sources = remember(parts) {
        parts.filterIsInstance<AIEChatPartData.Sources>().flatMap { it.sources }
    }
    // Suggestions after the text must not stop it streaming.
    val tail = parts.lastOrNull { data.visible(it) }
    val note = message.footer
    val footer: (@Composable RowScope.() -> Unit)? = note?.let {
        {
            Text(
                it,
                style = AIEType.xs.copy(fontWeight = FontWeight.Medium),
                color = AIE.colors.mutedForeground,
            )
        }
    }
    key(message.id) {
        AIEMessage(
            role = message.role,
            modifier = modifier,
            header = message.header,
            footer = footer,
        ) {
            AIEMessageAttachments(
                attachments = message.attachments.orEmpty(),
                onOpen = { onAction(idAction(AIUXActions.ATTACHMENT_OPEN, "attachmentId", it.id)) },
            )
            ChatParts(
                parts = parts,
                data = data,
                snapshot = snapshot,
                messageId = message.id,
                role = message.role,
                streamingPart = tail.takeIf { message.streaming == true },
                sources = sources,
                onAction = onAction,
            )
            if (thinking) AIEChatThinking()
            message.errorText?.let { error ->
                AIEMessageError(
                    error,
                    onRetry = { onAction(idAction(AIUXActions.ERROR_RETRY, "messageId", message.id)) },
                )
            }
        }
    }
}

/** Tools, approvals, artifacts and surfaces that no message refers to. */
@Composable
internal fun AIUXChatActivity(
    parts: List<AIEChatPartData>,
    data: AIUXChatData,
    snapshot: AIUXSnapshot,
    modifier: Modifier = Modifier,
    onAction: (AIUXAction) -> Unit = {},
) {
    AIEMessage(role = AIEMessageRole.ASSISTANT, modifier = modifier) {
        ChatParts(parts, data, snapshot, messageId = "", onAction = onAction)
    }
}

@Composable
private fun ChatParts(
    parts: List<AIEChatPartData>,
    data: AIUXChatData,
    snapshot: AIUXSnapshot,
    messageId: String,
    role: AIEMessageRole = AIEMessageRole.ASSISTANT,
    streamingPart: AIEChatPartData? = null,
    sources: List<AIESourceData> = emptyList(),
    onAction: (AIUXAction) -> Unit,
) {
    val draw: @Composable (AIEChatPartData) -> Unit = { part ->
        val passthrough = data.passthroughFor(part)
        if (passthrough != null) {
            Column(Modifier.fillMaxWidth()) {
                AIPart(
                    part = passthrough.part,
                    // Only the id is read, by the error part's Retry.
                    message = AIUXMessage(messageId, AIRole.Assistant),
                    snapshot = snapshot,
                    onAction = onAction,
                )
            }
        } else {
            AIEChatPart(
                part = part,
                role = role,
                streaming = part === streamingPart,
                sources = sources,
                onEvent = { onAction(it.toAction().fromPart(messageId, part.partId)) },
            )
        }
    }
    data.partGroups(parts).forEach { group ->
        key(aiuxChatPartKey(group.parts.first())) {
            if (group.trace) {
                AIETrace(Modifier.fillMaxWidth()) {
                    group.parts.forEach { part -> key(aiuxChatPartKey(part)) { draw(part) } }
                }
            } else {
                draw(group.parts.single())
            }
        }
    }
}
