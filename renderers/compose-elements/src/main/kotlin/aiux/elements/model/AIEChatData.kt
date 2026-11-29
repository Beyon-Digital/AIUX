@file:UseSerializers(AIERoundedIntSerializer::class, AIERoundedLongSerializer::class)

package aiux.elements.model

import androidx.compose.runtime.Immutable
import kotlinx.serialization.DeserializationStrategy
import kotlinx.serialization.Serializable
import kotlinx.serialization.Transient
import kotlinx.serialization.UseSerializers
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.JsonContentPolymorphicSerializer

/**
 * One chat part, discriminated by the wire `type` field. Each variant carries the fields of
 * its TS intersection flattened next to `type`/`id`. Unknown discriminators decode to
 * [Unsupported] instead of failing the whole chat.
 */
@Immutable
@Serializable(with = AIEChatPartSerializer::class)
sealed interface AIEChatPartData {

    /**
     * @param literal shows [text] as written instead of as markdown. Null follows the message role:
     * only the assistant writes markdown. Set by the host; it is not part of the wire format.
     */
    @Immutable
    @Serializable
    data class Text(
        val id: String,
        val text: String,
        @Transient val literal: Boolean? = null,
    ) : AIEChatPartData

    @Immutable
    @Serializable
    data class Reasoning(
        val id: String,
        val text: String,
        val streaming: Boolean? = null,
        val durationMs: Long? = null,
        val defaultOpen: Boolean? = null,
    ) : AIEChatPartData

    @Immutable
    @Serializable
    data class Tool(
        val id: String,
        val name: String,
        val state: AIEToolState = AIEToolState.INPUT_STREAMING,
        val title: String? = null,
        val input: JsonElement? = null,
        val output: JsonElement? = null,
        val errorText: String? = null,
        val streaming: Boolean? = null,
        val approval: AIEToolApprovalData? = null,
        val defaultOpen: Boolean? = null,
    ) : AIEChatPartData

    @Immutable
    @Serializable
    data class ChainOfThought(
        val id: String,
        val steps: List<AIEChainOfThoughtStepData> = emptyList(),
        val running: Boolean? = null,
        val title: String? = null,
        val defaultOpen: Boolean? = null,
    ) : AIEChatPartData

    @Immutable
    @Serializable
    data class Checkpoint(val id: String, val label: String) : AIEChatPartData

    @Immutable
    @Serializable
    data class Confirmation(
        val id: String,
        val title: String,
        val description: String? = null,
        val state: AIEConfirmationState = AIEConfirmationState.APPROVAL_REQUESTED,
        val approved: Boolean? = null,
        val resolvedLabel: String? = null,
        val toolName: String? = null,
        val input: JsonElement? = null,
    ) : AIEChatPartData

    @Immutable
    @Serializable
    data class Context(
        val id: String,
        val usedTokens: Long,
        val maxTokens: Long,
        val inputTokens: Long? = null,
        val outputTokens: Long? = null,
        val reasoningTokens: Long? = null,
        val cachedTokens: Long? = null,
        val costUsd: Double? = null,
        val modelId: String? = null,
    ) : AIEChatPartData

    @Immutable
    @Serializable
    data class FileTree(
        val id: String,
        val entries: List<AIEFileTreeEntryData> = emptyList(),
        val selectedPath: String? = null,
        val defaultExpanded: List<String>? = null,
    ) : AIEChatPartData

    @Immutable
    @Serializable
    data class InlineCitation(
        val id: String,
        val text: String? = null,
        val sources: List<AIESourceData> = emptyList(),
    ) : AIEChatPartData

    @Immutable
    @Serializable
    data class Plan(
        val id: String,
        val title: String,
        val description: String? = null,
        val streaming: Boolean? = null,
        val steps: List<AIEPlanStepData> = emptyList(),
        val defaultOpen: Boolean? = null,
    ) : AIEChatPartData

    @Immutable
    @Serializable
    data class Queue(
        val id: String,
        val items: List<AIEQueueItemData> = emptyList(),
        val streaming: Boolean? = null,
    ) : AIEChatPartData

    @Immutable
    @Serializable
    data class Sources(
        val id: String,
        val sources: List<AIESourceData> = emptyList(),
        val defaultOpen: Boolean? = null,
    ) : AIEChatPartData

    @Immutable
    @Serializable
    data class StackTrace(
        val id: String,
        val errorType: String? = null,
        val message: String,
        val frames: List<AIEStackFrameData> = emptyList(),
        val raw: String? = null,
        val defaultOpen: Boolean? = null,
    ) : AIEChatPartData

    @Immutable
    @Serializable
    data class Subagent(
        val id: String,
        val name: String,
        val status: AIEStepStatus = AIEStepStatus.PENDING,
        val model: String? = null,
        val durationMs: Long? = null,
        val task: String? = null,
        val tools: List<String>? = null,
        val calls: List<AIESubagentCallData>? = null,
        val output: String? = null,
        val defaultOpen: Boolean? = null,
    ) : AIEChatPartData

    @Immutable
    @Serializable
    data class Suggestion(
        val id: String,
        val suggestions: List<AIESuggestionItemData> = emptyList(),
    ) : AIEChatPartData

    @Immutable
    @Serializable
    data class Task(
        val id: String,
        val title: String,
        val status: AIEStepStatus = AIEStepStatus.PENDING,
        val items: List<AIETaskItemData> = emptyList(),
        val defaultOpen: Boolean? = null,
    ) : AIEChatPartData

    @Immutable
    @Serializable
    data class Terminal(
        val id: String,
        val command: String? = null,
        val output: String,
        val status: AIETerminalStatus = AIETerminalStatus.RUNNING,
        val exitCode: Int? = null,
        val defaultOpen: Boolean? = null,
    ) : AIEChatPartData

    @Immutable
    @Serializable
    data class TestResults(
        val id: String,
        val suites: List<AIETestSuiteData> = emptyList(),
        val durationMs: Long? = null,
        val defaultOpen: Boolean? = null,
    ) : AIEChatPartData

    /** A `type` this library does not know. The raw type string is kept for logging. */
    @Immutable
    @Serializable
    data class Unsupported(val type: String = "") : AIEChatPartData
}

/** The part's id, which identifies it in event payloads; null for [AIEChatPartData.Unsupported]. */
val AIEChatPartData.partId: String?
    get() = when (this) {
        is AIEChatPartData.Text -> id
        is AIEChatPartData.Reasoning -> id
        is AIEChatPartData.Tool -> id
        is AIEChatPartData.ChainOfThought -> id
        is AIEChatPartData.Checkpoint -> id
        is AIEChatPartData.Confirmation -> id
        is AIEChatPartData.Context -> id
        is AIEChatPartData.FileTree -> id
        is AIEChatPartData.InlineCitation -> id
        is AIEChatPartData.Plan -> id
        is AIEChatPartData.Queue -> id
        is AIEChatPartData.Sources -> id
        is AIEChatPartData.StackTrace -> id
        is AIEChatPartData.Subagent -> id
        is AIEChatPartData.Suggestion -> id
        is AIEChatPartData.Task -> id
        is AIEChatPartData.Terminal -> id
        is AIEChatPartData.TestResults -> id
        is AIEChatPartData.Unsupported -> null
    }

/** Dispatches on the `type` field; unknown or missing types become [AIEChatPartData.Unsupported]. */
object AIEChatPartSerializer : JsonContentPolymorphicSerializer<AIEChatPartData>(AIEChatPartData::class) {
    override fun selectDeserializer(element: JsonElement): DeserializationStrategy<AIEChatPartData> {
        val type = ((element as? JsonObject)?.get("type") as? JsonPrimitive)?.let { if (it.isString) it.content else null }
        return when (type) {
            "text" -> AIEChatPartData.Text.serializer()
            "reasoning" -> AIEChatPartData.Reasoning.serializer()
            "tool" -> AIEChatPartData.Tool.serializer()
            "chain-of-thought" -> AIEChatPartData.ChainOfThought.serializer()
            "checkpoint" -> AIEChatPartData.Checkpoint.serializer()
            "confirmation" -> AIEChatPartData.Confirmation.serializer()
            "context" -> AIEChatPartData.Context.serializer()
            "file-tree" -> AIEChatPartData.FileTree.serializer()
            "inline-citation" -> AIEChatPartData.InlineCitation.serializer()
            "plan" -> AIEChatPartData.Plan.serializer()
            "queue" -> AIEChatPartData.Queue.serializer()
            "sources" -> AIEChatPartData.Sources.serializer()
            "stack-trace" -> AIEChatPartData.StackTrace.serializer()
            "subagent" -> AIEChatPartData.Subagent.serializer()
            "suggestion" -> AIEChatPartData.Suggestion.serializer()
            "task" -> AIEChatPartData.Task.serializer()
            "terminal" -> AIEChatPartData.Terminal.serializer()
            "test-results" -> AIEChatPartData.TestResults.serializer()
            else -> AIEChatPartData.Unsupported.serializer()
        }
    }
}

/** Chat message: TS `Omit<MessageData, 'text'> & { text?, parts? }`. */
@Immutable
@Serializable
data class AIEChatMessageData(
    val id: String,
    val role: AIEMessageRole = AIEMessageRole.ASSISTANT,
    val text: String? = null,
    val streaming: Boolean? = null,
    val attachments: List<AIEAttachmentData>? = null,
    val header: String? = null,
    val footer: String? = null,
    val avatarUrl: String? = null,
    val avatarName: String? = null,
    @Serializable(with = AIEMessageActionListSerializer::class)
    val actions: List<AIEMessageAction>? = null,
    val feedback: AIEFeedback? = null,
    val errorText: String? = null,
    val parts: List<AIEChatPartData>? = null,
)

@Immutable
@Serializable
data class AIEChatData(
    val messages: List<AIEChatMessageData> = emptyList(),
    val input: AIEPromptInputData? = null,
    val status: AIEChatStatus? = null,
    val emptyTitle: String? = null,
    val emptyDescription: String? = null,
)
