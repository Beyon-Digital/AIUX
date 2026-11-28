@file:UseSerializers(AIERoundedIntSerializer::class, AIERoundedLongSerializer::class)

package aiux.elements.model

import androidx.compose.runtime.Immutable
import kotlinx.serialization.Serializable
import kotlinx.serialization.UseSerializers
import kotlinx.serialization.json.JsonElement

// Standalone element payloads. Field names match the camelCase wire names in elements.ts.
// Optional TS fields are nullable with a null default; required arrays default to emptyList().

@Immutable
@Serializable
data class AIESourceData(
    val id: String,
    val url: String,
    val title: String? = null,
    val quote: String? = null,
)

@Immutable
@Serializable
data class AIEAttachmentData(
    val id: String,
    val name: String,
    val mediaType: String? = null,
    val url: String? = null,
    val sizeBytes: Long? = null,
    val state: AIEAttachmentState? = null,
    val progress: Double? = null,
    val errorText: String? = null,
)

@Immutable
@Serializable
data class AIEChainOfThoughtStepData(
    val id: String,
    val title: String,
    val status: AIEStepStatus = AIEStepStatus.PENDING,
    val detail: String? = null,
    val results: List<String>? = null,
)

@Immutable
@Serializable
data class AIEChainOfThoughtData(
    val steps: List<AIEChainOfThoughtStepData> = emptyList(),
    val running: Boolean? = null,
    val title: String? = null,
    val defaultOpen: Boolean? = null,
)

@Immutable
@Serializable
data class AIECheckpointData(
    val id: String,
    val label: String,
)

@Immutable
@Serializable
data class AIEConfirmationData(
    val id: String,
    val title: String,
    val description: String? = null,
    val state: AIEConfirmationState = AIEConfirmationState.APPROVAL_REQUESTED,
    val approved: Boolean? = null,
    /** Replaces "Approved" / "Denied" on the resolved trace line, e.g. "Expired". */
    val resolvedLabel: String? = null,
    /** The tool that runs on approval, when the approval gates a tool. */
    val toolName: String? = null,
    /** What runs on approval, shown above Deny / Approve while the approval is requested. */
    val input: JsonElement? = null,
)

@Immutable
@Serializable
data class AIEContextData(
    val usedTokens: Long,
    val maxTokens: Long,
    val inputTokens: Long? = null,
    val outputTokens: Long? = null,
    val reasoningTokens: Long? = null,
    val cachedTokens: Long? = null,
    val costUsd: Double? = null,
    val modelId: String? = null,
)

@Immutable
@Serializable
data class AIEFileTreeEntryData(
    val path: String,
    val kind: AIEFileEntryKind = AIEFileEntryKind.FILE,
)

@Immutable
@Serializable
data class AIEFileTreeData(
    val entries: List<AIEFileTreeEntryData> = emptyList(),
    val selectedPath: String? = null,
    val defaultExpanded: List<String>? = null,
)

@Immutable
@Serializable
data class AIEInlineCitationData(
    val text: String? = null,
    val sources: List<AIESourceData> = emptyList(),
)

@Immutable
@Serializable
data class AIEMessageData(
    val id: String,
    val role: AIEMessageRole = AIEMessageRole.ASSISTANT,
    val text: String,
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
)

@Immutable
@Serializable
data class AIEModelOptionData(
    val id: String,
    val name: String,
    val provider: String? = null,
    val description: String? = null,
)

@Immutable
@Serializable
data class AIEModelEffortData(
    val id: String,
    val label: String,
)

@Immutable
@Serializable
data class AIEModelSelectorData(
    val models: List<AIEModelOptionData> = emptyList(),
    val selectedModelId: String,
    val efforts: List<AIEModelEffortData>? = null,
    val selectedEffortId: String? = null,
)

@Immutable
@Serializable
data class AIEPlanStepData(
    val id: String,
    val title: String,
    val status: AIEStepStatus = AIEStepStatus.PENDING,
    val detail: String? = null,
)

@Immutable
@Serializable
data class AIEPlanData(
    val title: String,
    val description: String? = null,
    val streaming: Boolean? = null,
    val steps: List<AIEPlanStepData> = emptyList(),
    val defaultOpen: Boolean? = null,
)

@Immutable
@Serializable
data class AIEPromptInputData(
    val value: String? = null,
    val placeholder: String? = null,
    val status: AIEChatStatus? = null,
    val attachments: List<AIEAttachmentData>? = null,
    val canAttach: Boolean? = null,
    val disabled: Boolean? = null,
    val modelSelector: AIEModelSelectorData? = null,
)

@Immutable
@Serializable
data class AIEQueueItemData(
    val id: String,
    val title: String,
    val status: AIEQueueItemStatus = AIEQueueItemStatus.PENDING,
    val description: String? = null,
)

@Immutable
@Serializable
data class AIEQueueData(
    val items: List<AIEQueueItemData> = emptyList(),
    val streaming: Boolean? = null,
)

@Immutable
@Serializable
data class AIEReasoningData(
    val text: String,
    val streaming: Boolean? = null,
    val durationMs: Long? = null,
    val defaultOpen: Boolean? = null,
)

@Immutable
@Serializable
data class AIESourcesData(
    val sources: List<AIESourceData> = emptyList(),
    val defaultOpen: Boolean? = null,
)

@Immutable
@Serializable
data class AIEStackFrameData(
    val functionName: String? = null,
    val file: String? = null,
    val line: Int? = null,
    val column: Int? = null,
    val internal: Boolean? = null,
)

@Immutable
@Serializable
data class AIEStackTraceData(
    val errorType: String? = null,
    val message: String,
    val frames: List<AIEStackFrameData> = emptyList(),
    val raw: String? = null,
    val defaultOpen: Boolean? = null,
)

@Immutable
@Serializable
data class AIESubagentCallData(
    val id: String,
    val title: String,
    val status: AIEStepStatus = AIEStepStatus.PENDING,
)

@Immutable
@Serializable
data class AIESubagentData(
    val name: String,
    val status: AIEStepStatus = AIEStepStatus.PENDING,
    val model: String? = null,
    val durationMs: Long? = null,
    val task: String? = null,
    val tools: List<String>? = null,
    val calls: List<AIESubagentCallData>? = null,
    val output: String? = null,
    val defaultOpen: Boolean? = null,
)

@Immutable
@Serializable
data class AIESuggestionItemData(
    val id: String,
    val label: String,
    val prompt: String? = null,
)

@Immutable
@Serializable
data class AIESuggestionData(
    val suggestions: List<AIESuggestionItemData> = emptyList(),
)

@Immutable
@Serializable
data class AIETaskItemData(
    val id: String,
    val title: String,
    val status: AIEStepStatus = AIEStepStatus.PENDING,
    val icon: AIETaskItemIcon? = null,
    val files: List<String>? = null,
)

@Immutable
@Serializable
data class AIETaskData(
    val title: String,
    val status: AIEStepStatus = AIEStepStatus.PENDING,
    val items: List<AIETaskItemData> = emptyList(),
    val defaultOpen: Boolean? = null,
)

@Immutable
@Serializable
data class AIETerminalData(
    val command: String? = null,
    val output: String,
    val status: AIETerminalStatus = AIETerminalStatus.RUNNING,
    val exitCode: Int? = null,
    val defaultOpen: Boolean? = null,
)

@Immutable
@Serializable
data class AIETestCaseData(
    val name: String,
    val status: AIETestStatus = AIETestStatus.PASSED,
    val durationMs: Long? = null,
    val errorMessage: String? = null,
    val errorStack: String? = null,
)

@Immutable
@Serializable
data class AIETestSuiteData(
    val name: String,
    val tests: List<AIETestCaseData> = emptyList(),
)

@Immutable
@Serializable
data class AIETestResultsData(
    val suites: List<AIETestSuiteData> = emptyList(),
    val durationMs: Long? = null,
    val defaultOpen: Boolean? = null,
)

@Immutable
@Serializable
data class AIEToolApprovalData(
    val id: String,
    val title: String? = null,
    val description: String? = null,
)

@Immutable
@Serializable
data class AIEToolData(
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
)
