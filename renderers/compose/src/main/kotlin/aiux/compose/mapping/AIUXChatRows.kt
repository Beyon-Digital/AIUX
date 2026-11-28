package aiux.compose.mapping

import aiux.elements.model.AIEChatMessageData
import aiux.elements.model.AIEChatPartData
import aiux.elements.model.AIEChatStatus
import aiux.elements.model.AIEMessageRole
import aiux.elements.model.AIESuggestionItemData

// Row layout of the conversation. Pure, no Compose. It follows the element chat, whose own
// helpers cannot see passthrough parts.

/** A row of the conversation: a message, the free standing "Thinking" line, or session activity. */
internal data class AIUXChatRow(
    val key: String,
    val message: AIEChatMessageData? = null,
    val thinking: Boolean = false,
    val activity: List<AIEChatPartData> = emptyList(),
) {
    /** The reader's messages anchor the scroll. */
    val anchor: Boolean get() = message?.role == AIEMessageRole.USER
}

internal data class AIUXChatLayout(
    /** Empty when there is nothing to show yet. */
    val rows: List<AIUXChatRow>,
    /** The latest message's suggestions, shown above the composer. */
    val suggestions: List<AIESuggestionItemData>,
)

private const val ThinkingRowKey = "aiux.chat.thinking"
private const val ActivityRowKey = "aiux.chat.activity"

/**
 * False for parts that draw nothing in the message list: unknown types, empty content, and
 * suggestions, which sit above the composer instead.
 */
internal fun AIUXChatData.visible(part: AIEChatPartData): Boolean = when (part) {
    is AIEChatPartData.Text -> part.text.isNotEmpty()
    is AIEChatPartData.Reasoning -> part.text.isNotBlank() || part.streaming == true
    is AIEChatPartData.Sources -> part.sources.isNotEmpty()
    is AIEChatPartData.InlineCitation -> !part.text.isNullOrEmpty() || part.sources.isNotEmpty()
    is AIEChatPartData.Queue -> part.items.isNotEmpty()
    is AIEChatPartData.FileTree -> part.entries.isNotEmpty()
    is AIEChatPartData.Suggestion -> false
    is AIEChatPartData.Unsupported -> passthroughFor(part) != null
    else -> true
}

internal fun aiuxChatLayout(data: AIUXChatData): AIUXChatLayout {
    val messages = data.chat.messages
    val busy = data.chat.status == AIEChatStatus.SUBMITTED || data.chat.status == AIEChatStatus.STREAMING
    val last = messages.lastOrNull()
    val hasActivity = data.activity.isNotEmpty()

    val waitingForReply = busy && (last == null || last.role == AIEMessageRole.USER)
    val waitingInLast = last != null && last.role != AIEMessageRole.USER &&
        (busy || last.streaming == true) &&
        last.errorText.isNullOrEmpty() &&
        last.parts.orEmpty().none { data.visible(it) }

    // A repeated id would crash the lazy list, so later ones get a suffix.
    val seen = mutableMapOf<String, Int>()
    val rows = messages.mapIndexedNotNull { index, message ->
        val count = seen.merge(message.id, 1, Int::plus) ?: 1
        val thinking = waitingInLast && index == messages.lastIndex
        // A message with nothing to draw gets no row, so it leaves no gap.
        val drawn = thinking ||
            message.parts.orEmpty().any { data.visible(it) } ||
            !message.attachments.isNullOrEmpty() ||
            !message.errorText.isNullOrEmpty() ||
            !message.header.isNullOrEmpty() ||
            !message.footer.isNullOrEmpty()
        if (!drawn) return@mapIndexedNotNull null
        AIUXChatRow(if (count == 1) message.id else "${message.id}#$count", message, thinking)
    }.toMutableList()

    if (waitingForReply && !hasActivity) rows += AIUXChatRow(ThinkingRowKey, thinking = true)
    if (hasActivity) rows += AIUXChatRow(ActivityRowKey, activity = data.activity)

    return AIUXChatLayout(
        rows = rows,
        suggestions = last?.parts.orEmpty()
            .filterIsInstance<AIEChatPartData.Suggestion>()
            .flatMap { it.suggestions },
    )
}

/** Parts that draw as trace lines. Neighbours share one trace column. */
private fun isTrace(part: AIEChatPartData): Boolean = when (part) {
    is AIEChatPartData.ChainOfThought,
    is AIEChatPartData.Confirmation,
    is AIEChatPartData.Plan,
    is AIEChatPartData.Queue,
    is AIEChatPartData.Reasoning,
    is AIEChatPartData.Sources,
    is AIEChatPartData.StackTrace,
    is AIEChatPartData.Subagent,
    is AIEChatPartData.Task,
    is AIEChatPartData.Terminal,
    is AIEChatPartData.TestResults,
    is AIEChatPartData.Tool,
    -> true
    else -> false
}

/** One trace column of neighbouring trace parts, or a single other part. */
internal data class AIUXChatPartGroup(val trace: Boolean, val parts: List<AIEChatPartData>)

/** Visible parts in order, with consecutive trace-like parts gathered together. */
internal fun AIUXChatData.partGroups(parts: List<AIEChatPartData>): List<AIUXChatPartGroup> {
    val groups = mutableListOf<AIUXChatPartGroup>()
    for (part in parts.filter { visible(it) }) {
        val trace = isTrace(part)
        val last = groups.lastOrNull()
        if (trace && last?.trace == true) {
            groups[groups.lastIndex] = last.copy(parts = last.parts + part)
        } else {
            groups += AIUXChatPartGroup(trace, listOf(part))
        }
    }
    return groups
}

/** Follows the part, so the reader's open choices survive new parts arriving. */
internal fun aiuxChatPartKey(part: AIEChatPartData): String {
    val id = when (part) {
        is AIEChatPartData.Text -> part.id
        is AIEChatPartData.Reasoning -> part.id
        is AIEChatPartData.Tool -> part.id
        is AIEChatPartData.ChainOfThought -> part.id
        is AIEChatPartData.Checkpoint -> part.id
        is AIEChatPartData.Confirmation -> part.id
        is AIEChatPartData.Context -> part.id
        is AIEChatPartData.FileTree -> part.id
        is AIEChatPartData.InlineCitation -> part.id
        is AIEChatPartData.Plan -> part.id
        is AIEChatPartData.Queue -> part.id
        is AIEChatPartData.Sources -> part.id
        is AIEChatPartData.StackTrace -> part.id
        is AIEChatPartData.Subagent -> part.id
        is AIEChatPartData.Suggestion -> part.id
        is AIEChatPartData.Task -> part.id
        is AIEChatPartData.Terminal -> part.id
        is AIEChatPartData.TestResults -> part.id
        is AIEChatPartData.Unsupported -> part.type
    }
    return "${part.javaClass.simpleName}:$id"
}
