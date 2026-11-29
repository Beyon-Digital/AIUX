package aiux.elements.model

import kotlinx.serialization.KSerializer
import kotlinx.serialization.builtins.ListSerializer
import kotlinx.serialization.builtins.serializer
import kotlinx.serialization.encoding.Decoder
import kotlinx.serialization.encoding.Encoder
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

// Wire values mirror adapters/shared/src/elements.ts. Every enum property that uses these
// must declare a default (the first documented value) so AIEJson coerces unknown values.

@Serializable
enum class AIEStepStatus {
    @SerialName("pending") PENDING,
    @SerialName("running") RUNNING,
    @SerialName("complete") COMPLETE,
    @SerialName("error") ERROR,
}

@Serializable
enum class AIEChatStatus {
    @SerialName("ready") READY,
    @SerialName("submitted") SUBMITTED,
    @SerialName("streaming") STREAMING,
    @SerialName("error") ERROR,
}

@Serializable
enum class AIEToolState {
    @SerialName("input-streaming") INPUT_STREAMING,
    @SerialName("input-available") INPUT_AVAILABLE,
    @SerialName("approval-requested") APPROVAL_REQUESTED,
    @SerialName("approval-responded") APPROVAL_RESPONDED,
    @SerialName("output-available") OUTPUT_AVAILABLE,
    @SerialName("output-error") OUTPUT_ERROR,
    @SerialName("output-denied") OUTPUT_DENIED,
}

@Serializable
enum class AIEAlign {
    @SerialName("start") START,
    @SerialName("end") END,
}

@Serializable
enum class AIEAttachmentState {
    @SerialName("done") DONE,
    @SerialName("idle") IDLE,
    @SerialName("uploading") UPLOADING,
    @SerialName("processing") PROCESSING,
    @SerialName("error") ERROR,
}

@Serializable
enum class AIEConfirmationState {
    @SerialName("approval-requested") APPROVAL_REQUESTED,
    @SerialName("approval-responded") APPROVAL_RESPONDED,
    @SerialName("output-available") OUTPUT_AVAILABLE,
    @SerialName("output-denied") OUTPUT_DENIED,
}

@Serializable
enum class AIEMessageRole {
    @SerialName("assistant") ASSISTANT,
    @SerialName("user") USER,
    @SerialName("system") SYSTEM,
}

@Serializable
enum class AIEMessageAction {
    @SerialName("copy") COPY,
    @SerialName("retry") RETRY,
    @SerialName("good") GOOD,
    @SerialName("bad") BAD,
    @SerialName("edit") EDIT,
}

@Serializable
enum class AIEFeedback {
    @SerialName("good") GOOD,
    @SerialName("bad") BAD,
}

@Serializable
enum class AIEFileEntryKind {
    @SerialName("file") FILE,
    @SerialName("folder") FOLDER,
}

@Serializable
enum class AIEQueueItemStatus {
    @SerialName("pending") PENDING,
    @SerialName("in_progress") IN_PROGRESS,
    @SerialName("completed") COMPLETED,
}

@Serializable
enum class AIETaskItemIcon {
    @SerialName("none") NONE,
    @SerialName("search") SEARCH,
    @SerialName("file") FILE,
}

@Serializable
enum class AIETerminalStatus {
    @SerialName("running") RUNNING,
    @SerialName("done") DONE,
    @SerialName("error") ERROR,
}

@Serializable
enum class AIETestStatus {
    @SerialName("passed") PASSED,
    @SerialName("failed") FAILED,
    @SerialName("skipped") SKIPPED,
    @SerialName("running") RUNNING,
}

/** Drops action names this build does not know instead of failing the whole message. */
object AIEMessageActionListSerializer : KSerializer<List<AIEMessageAction>> {
    private val strings = ListSerializer(String.serializer())
    override val descriptor = strings.descriptor

    override fun deserialize(decoder: Decoder): List<AIEMessageAction> =
        strings.deserialize(decoder).mapNotNull { raw ->
            AIEMessageAction.entries.firstOrNull { it.name.lowercase() == raw }
        }

    override fun serialize(encoder: Encoder, value: List<AIEMessageAction>) =
        strings.serialize(encoder, value.map { it.name.lowercase() })
}
