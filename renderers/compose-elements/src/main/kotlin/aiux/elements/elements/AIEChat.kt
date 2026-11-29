package aiux.elements.elements

import aiux.elements.foundation.AIEEvent
import aiux.elements.foundation.AIEEventHandler
import aiux.elements.model.AIEChainOfThoughtData
import aiux.elements.model.AIEChatData
import aiux.elements.model.AIEChatMessageData
import aiux.elements.model.AIEChatPartData
import aiux.elements.model.AIEChatStatus
import aiux.elements.model.AIECheckpointData
import aiux.elements.model.AIEConfirmationData
import aiux.elements.model.AIEContextData
import aiux.elements.model.AIEFileTreeData
import aiux.elements.model.AIEInlineCitationData
import aiux.elements.model.AIEMessageAction
import aiux.elements.model.AIEMessageData
import aiux.elements.model.AIEMessageRole
import aiux.elements.model.AIEPlanData
import aiux.elements.model.AIEPromptInputData
import aiux.elements.model.AIEQueueData
import aiux.elements.model.AIEReasoningData
import aiux.elements.model.AIESourceData
import aiux.elements.model.AIESourcesData
import aiux.elements.model.AIEStackTraceData
import aiux.elements.model.AIESubagentData
import aiux.elements.model.AIESuggestionData
import aiux.elements.model.AIESuggestionItemData
import aiux.elements.model.AIETaskData
import aiux.elements.model.AIETerminalData
import aiux.elements.model.AIETestResultsData
import aiux.elements.model.AIEToolData
import aiux.elements.model.partId
import aiux.elements.primitives.AIEFlowRow
import aiux.elements.primitives.AIETrace
import aiux.elements.primitives.AIETraceLine
import aiux.elements.primitives.AIETraceStatus
import aiux.elements.scroller.AIEMessageScroller
import aiux.elements.scroller.AIEScrollPosition
import aiux.elements.theme.AIE
import aiux.elements.theme.AIESize
import aiux.elements.theme.AIESpace
import aiux.elements.theme.AIEType
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.key
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalClipboardManager
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import kotlinx.coroutines.delay
import kotlinx.serialization.json.JsonPrimitive

// Presentation: pure, no Compose.

data class AIEChatEmptyState(val title: String, val description: String)

/** Where the "Thinking" line goes: inside the message [messageId], or on a row of its own. */
data class AIEChatThinkingPlace(val messageId: String? = null)

data class AIEChatPresentation(
    /** Set when there is nothing to show yet. */
    val empty: AIEChatEmptyState?,
    val thinking: AIEChatThinkingPlace?,
    /** The latest message's suggestions, shown above the input. */
    val suggestions: List<AIESuggestionItemData>,
    /** The composer's data. Its status falls back to the chat's. */
    val input: AIEPromptInputData,
)

private const val DefaultEmptyTitle = "Start a conversation"
private const val DefaultEmptyDescription = "Send a message to begin."

fun aieChatPresentation(data: AIEChatData): AIEChatPresentation {
    val busy = data.status == AIEChatStatus.SUBMITTED || data.status == AIEChatStatus.STREAMING
    val last = data.messages.lastOrNull()
    val parts = last?.let(::aieChatParts).orEmpty()

    var empty: AIEChatEmptyState? = null
    var thinking: AIEChatThinkingPlace? = null
    if (last == null || last.role == AIEMessageRole.USER) {
        if (busy) {
            thinking = AIEChatThinkingPlace()
        } else if (last == null) {
            empty = AIEChatEmptyState(
                data.emptyTitle ?: DefaultEmptyTitle,
                data.emptyDescription ?: DefaultEmptyDescription,
            )
        }
    } else if (
        (busy || last.streaming == true) &&
        last.errorText.isNullOrEmpty() &&
        parts.none(::aieChatPartVisible)
    ) {
        thinking = AIEChatThinkingPlace(last.id)
    }

    val input = data.input ?: AIEPromptInputData()
    return AIEChatPresentation(
        empty = empty,
        thinking = thinking,
        suggestions = parts.filterIsInstance<AIEChatPartData.Suggestion>().flatMap { it.suggestions },
        input = input.copy(status = input.status ?: data.status),
    )
}

/** The parts of a message. Plain `text` reads as one text part after any other parts. */
internal fun aieChatParts(message: AIEChatMessageData): List<AIEChatPartData> {
    val parts = message.parts.orEmpty()
    val text = message.text
    if (text.isNullOrEmpty() || parts.any { it is AIEChatPartData.Text }) return parts
    return parts + AIEChatPartData.Text("${message.id}-text", text)
}

/**
 * False for parts that draw nothing in the message list: unknown types, empty content, and
 * suggestions, which sit above the input instead.
 */
internal fun aieChatPartVisible(part: AIEChatPartData): Boolean = when (part) {
    is AIEChatPartData.Text -> part.text.isNotEmpty()
    is AIEChatPartData.Reasoning -> part.text.isNotBlank() || part.streaming == true
    is AIEChatPartData.Sources -> part.sources.isNotEmpty()
    is AIEChatPartData.InlineCitation -> !part.text.isNullOrEmpty() || part.sources.isNotEmpty()
    is AIEChatPartData.Queue -> part.items.isNotEmpty()
    is AIEChatPartData.FileTree -> part.entries.isNotEmpty()
    is AIEChatPartData.ChainOfThought,
    is AIEChatPartData.Checkpoint,
    is AIEChatPartData.Confirmation,
    is AIEChatPartData.Context,
    is AIEChatPartData.Plan,
    is AIEChatPartData.StackTrace,
    is AIEChatPartData.Subagent,
    is AIEChatPartData.Task,
    is AIEChatPartData.Terminal,
    is AIEChatPartData.TestResults,
    is AIEChatPartData.Tool,
    -> true
    is AIEChatPartData.Suggestion, is AIEChatPartData.Unsupported -> false
}

/** Parts that draw as trace lines. Neighbours share one trace column. */
internal fun aieChatPartIsTrace(part: AIEChatPartData): Boolean = when (part) {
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
    is AIEChatPartData.Checkpoint,
    is AIEChatPartData.Context,
    is AIEChatPartData.FileTree,
    is AIEChatPartData.InlineCitation,
    is AIEChatPartData.Suggestion,
    is AIEChatPartData.Text,
    is AIEChatPartData.Unsupported,
    -> false
}

/** Follows the part, so the reader's open choices survive new parts arriving. */
internal fun aieChatPartKey(part: AIEChatPartData): String = when (part) {
    is AIEChatPartData.Text -> "text:${part.id}"
    is AIEChatPartData.Reasoning -> "reasoning:${part.id}"
    is AIEChatPartData.Tool -> "tool:${part.id}"
    is AIEChatPartData.ChainOfThought -> "chain-of-thought:${part.id}"
    is AIEChatPartData.Checkpoint -> "checkpoint:${part.id}"
    is AIEChatPartData.Confirmation -> "confirmation:${part.id}"
    is AIEChatPartData.Context -> "context:${part.id}"
    is AIEChatPartData.FileTree -> "file-tree:${part.id}"
    is AIEChatPartData.InlineCitation -> "inline-citation:${part.id}"
    is AIEChatPartData.Plan -> "plan:${part.id}"
    is AIEChatPartData.Queue -> "queue:${part.id}"
    is AIEChatPartData.Sources -> "sources:${part.id}"
    is AIEChatPartData.StackTrace -> "stack-trace:${part.id}"
    is AIEChatPartData.Subagent -> "subagent:${part.id}"
    is AIEChatPartData.Suggestion -> "suggestion:${part.id}"
    is AIEChatPartData.Task -> "task:${part.id}"
    is AIEChatPartData.Terminal -> "terminal:${part.id}"
    is AIEChatPartData.TestResults -> "test-results:${part.id}"
    is AIEChatPartData.Unsupported -> "unsupported:${part.type}"
}

/** One trace column of neighbouring trace parts, or a single other part. */
internal data class AIEChatPartGroup(val trace: Boolean, val parts: List<AIEChatPartData>) {
    val key: String get() = aieChatPartKey(parts.first())
}

/** Visible parts in order, with consecutive trace-like parts gathered together. */
internal fun aieChatPartGroups(parts: List<AIEChatPartData>): List<AIEChatPartGroup> {
    val groups = mutableListOf<AIEChatPartGroup>()
    for (part in parts.filter(::aieChatPartVisible)) {
        val trace = aieChatPartIsTrace(part)
        val last = groups.lastOrNull()
        if (trace && last?.trace == true) {
            groups[groups.lastIndex] = last.copy(parts = last.parts + part)
        } else {
            groups += AIEChatPartGroup(trace, listOf(part))
        }
    }
    return groups
}

/** Targets of the `aiux-cite:<id>` links in a message's text. */
internal fun aieChatCitedSources(parts: List<AIEChatPartData>): List<AIESourceData> = parts.flatMap {
    when (it) {
        is AIEChatPartData.Sources -> it.sources
        is AIEChatPartData.InlineCitation -> it.sources
        else -> emptyList()
    }
}

/** [onEvent] for one part of a message: every event also carries `messageId` and `partId`. */
internal fun aieChatPartHandler(
    messageId: String,
    part: AIEChatPartData,
    onEvent: AIEEventHandler,
): AIEEventHandler = { onEvent(it.fromPart(messageId, part.partId)) }

/**
 * A suggestion pressed above the input, with the `messageId` and `partId` of the part of [message]
 * that offered it. Other events come back unchanged.
 */
fun aieChatSuggestionEvent(event: AIEEvent, message: AIEChatMessageData?): AIEEvent {
    if (message == null) return event
    val id = (event.payload["suggestionId"] as? JsonPrimitive)?.content ?: return event
    val part = aieChatParts(message)
        .filterIsInstance<AIEChatPartData.Suggestion>()
        .firstOrNull { part -> part.suggestions.any { it.id == id } }
        ?: return event
    return event.fromPart(message.id, part.id)
}

/** The message as the message element reads it. Its text is every text part, and is what Copy writes. */
internal fun aieChatMessageData(message: AIEChatMessageData): AIEMessageData = AIEMessageData(
    id = message.id,
    role = message.role,
    text = aieChatParts(message).filterIsInstance<AIEChatPartData.Text>().joinToString("\n\n") { it.text },
    streaming = message.streaming,
    attachments = message.attachments,
    header = message.header,
    footer = message.footer,
    avatarUrl = message.avatarUrl,
    avatarName = message.avatarName,
    actions = message.actions,
    feedback = message.feedback,
    errorText = message.errorText,
)

/** A row of the conversation. [message] is null for the free standing "Thinking" row. */
internal data class AIEChatRow(
    val key: String,
    val message: AIEChatMessageData?,
    val thinking: Boolean = false,
) {
    /** The reader's messages anchor the scroll. */
    val anchor: Boolean get() = message?.role == AIEMessageRole.USER
}

private const val ThinkingRowKey = "aiux.chat.thinking"

/** A message with nothing to draw gets no row, so it leaves no gap. */
private fun hasRow(message: AIEChatMessageData): Boolean =
    aieChatParts(message).any(::aieChatPartVisible) ||
        !message.attachments.isNullOrEmpty() ||
        !message.actions.isNullOrEmpty() ||
        !message.errorText.isNullOrEmpty() ||
        !message.header.isNullOrEmpty() ||
        !message.footer.isNullOrEmpty()

internal fun aieChatRows(data: AIEChatData, thinking: AIEChatThinkingPlace?): List<AIEChatRow> {
    // A repeated id would crash the lazy list, so later ones get a suffix.
    val seen = mutableMapOf<String, Int>()
    val rows = data.messages.mapNotNull { message ->
        val count = seen.merge(message.id, 1, Int::plus) ?: 1
        val waiting = thinking?.messageId == message.id && message === data.messages.last()
        if (!waiting && !hasRow(message)) return@mapNotNull null
        AIEChatRow(if (count == 1) message.id else "${message.id}#$count", message, waiting)
    }
    return if (thinking != null && thinking.messageId == null) {
        rows + AIEChatRow(ThinkingRowKey, message = null, thinking = true)
    } else {
        rows
    }
}

// Wire parts as element data.

internal fun AIEChatPartData.Reasoning.toData() = AIEReasoningData(text, streaming, durationMs, defaultOpen)

internal fun AIEChatPartData.Tool.toData() =
    AIEToolData(id, name, state, title, input, output, errorText, streaming, approval, defaultOpen)

internal fun AIEChatPartData.ChainOfThought.toData() =
    AIEChainOfThoughtData(steps, running, title, defaultOpen)

internal fun AIEChatPartData.Checkpoint.toData() = AIECheckpointData(id, label)

internal fun AIEChatPartData.Confirmation.toData() =
    AIEConfirmationData(id, title, description, state, approved, resolvedLabel, toolName, input)

internal fun AIEChatPartData.Context.toData() = AIEContextData(
    usedTokens, maxTokens, inputTokens, outputTokens, reasoningTokens, cachedTokens, costUsd, modelId,
)

internal fun AIEChatPartData.FileTree.toData() = AIEFileTreeData(entries, selectedPath, defaultExpanded)

internal fun AIEChatPartData.InlineCitation.toData() = AIEInlineCitationData(text, sources)

internal fun AIEChatPartData.Plan.toData() =
    AIEPlanData(title, description, streaming, steps, defaultOpen)

internal fun AIEChatPartData.Queue.toData() = AIEQueueData(items, streaming)

internal fun AIEChatPartData.Sources.toData() = AIESourcesData(sources, defaultOpen)

internal fun AIEChatPartData.StackTrace.toData() =
    AIEStackTraceData(errorType, message, frames, raw, defaultOpen)

internal fun AIEChatPartData.Subagent.toData() =
    AIESubagentData(name, status, model, durationMs, task, tools, calls, output, defaultOpen)

internal fun AIEChatPartData.Suggestion.toData() = AIESuggestionData(suggestions)

internal fun AIEChatPartData.Task.toData() = AIETaskData(title, status, items, defaultOpen)

internal fun AIEChatPartData.Terminal.toData() =
    AIETerminalData(command, output, status, exitCode, defaultOpen)

internal fun AIEChatPartData.TestResults.toData() = AIETestResultsData(suites, durationMs, defaultOpen)

// Slot components.

private const val CopiedMillis = 2000L

/** Shown while a reply has started and has nothing to show yet. */
@Composable
fun AIEChatThinking(modifier: Modifier = Modifier) {
    AIETraceLine(title = "Thinking", status = AIETraceStatus.Running, modifier = modifier)
}

/** One title and one sentence, centred. Scrolls when the keyboard leaves little room. */
@Composable
fun AIEChatEmpty(title: String, description: String, modifier: Modifier = Modifier) {
    Column(
        modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(AIESpace.s4),
        verticalArrangement = Arrangement.spacedBy(AIESpace.s2, Alignment.CenterVertically),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Text(
            title,
            modifier = Modifier.semantics { heading() },
            color = AIE.colors.foreground,
            style = AIEType.xl,
            textAlign = TextAlign.Center,
        )
        Text(description, color = AIE.colors.mutedForeground, style = AIEType.sm, textAlign = TextAlign.Center)
    }
}

/**
 * One part drawn by its element. Suggestions and unknown types render nothing.
 *
 * @param role places a text part: the reader's muted bubble or the assistant's plain text.
 * @param streaming the text is still arriving.
 * @param sources targets of `aiux-cite:` links in a text part.
 */
@Composable
fun AIEChatPart(
    part: AIEChatPartData,
    modifier: Modifier = Modifier,
    role: AIEMessageRole = AIEMessageRole.ASSISTANT,
    streaming: Boolean = false,
    sources: List<AIESourceData> = emptyList(),
    onEvent: AIEEventHandler = {},
) {
    when (part) {
        is AIEChatPartData.Text -> AIEMessageContent(
            text = part.text,
            role = role,
            modifier = modifier,
            streaming = streaming,
            sources = sources,
            onLink = { onEvent(aieMessageLinkEvent(it)) },
            onCitationOpen = { onEvent(aieSourceOpenEvent(it)) },
            literal = part.literal ?: aieMessageIsLiteral(role),
        )
        is AIEChatPartData.Reasoning -> AIEReasoningView(part.toData(), onEvent, modifier)
        is AIEChatPartData.Tool -> AIEToolView(part.toData(), onEvent, modifier)
        is AIEChatPartData.ChainOfThought -> AIEChainOfThoughtView(part.toData(), modifier)
        is AIEChatPartData.Checkpoint -> AIECheckpointView(part.toData(), onEvent, modifier)
        is AIEChatPartData.Confirmation -> AIEConfirmationView(part.toData(), onEvent, modifier)
        is AIEChatPartData.Context -> AIEContextView(part.toData(), onEvent, modifier)
        is AIEChatPartData.FileTree -> AIEFileTreeView(part.toData(), onEvent, modifier)
        is AIEChatPartData.InlineCitation -> AIEInlineCitationView(part.toData(), onEvent, modifier)
        is AIEChatPartData.Plan -> AIEPlanView(part.toData(), onEvent, modifier)
        is AIEChatPartData.Queue -> AIEQueueView(part.toData(), onEvent, modifier)
        is AIEChatPartData.Sources -> AIESourcesView(part.toData(), onEvent, modifier)
        is AIEChatPartData.StackTrace -> AIEStackTraceView(part.toData(), onEvent, modifier)
        is AIEChatPartData.Subagent -> AIESubagentView(part.toData(), onEvent, modifier)
        is AIEChatPartData.Task -> AIETaskView(part.toData(), onEvent, modifier)
        is AIEChatPartData.Terminal -> AIETerminalView(part.toData(), onEvent, modifier)
        is AIEChatPartData.TestResults -> AIETestResultsView(part.toData(), onEvent, modifier)
        is AIEChatPartData.Suggestion, is AIEChatPartData.Unsupported -> Unit
    }
}

/**
 * One message and its parts: text, element parts and shared trace columns, in order. Footer and
 * error events carry the message's id; events raised by a part also carry the part's id.
 *
 * @param thinking shows the "Thinking" line in the body.
 */
@Composable
fun AIEChatMessage(
    message: AIEChatMessageData,
    modifier: Modifier = Modifier,
    thinking: Boolean = false,
    onEvent: AIEEventHandler = {},
) {
    val parts = remember(message) { aieChatParts(message) }
    // Joins every text part, so it is rebuilt only when the message changes.
    val data = remember(message) { aieChatMessageData(message) }
    val actions = aieMessagePresentation(data).actions
    val sources = remember(parts) { aieChatCitedSources(parts) }
    // Suggestions and unknown parts after the text must not stop it streaming.
    val tail = parts.lastOrNull(::aieChatPartVisible)
    // Keyed so the copied state never carries over to another message.
    key(message.id) {
        val copy = remember { AIEMessageCopyState() }
        val clipboard = LocalClipboardManager.current
        LaunchedEffect(copy.presses) {
            if (copy.presses > 0) {
                delay(CopiedMillis)
                copy.expire()
            }
        }
        val perform: (AIEMessageAction) -> Unit = { action ->
            aieMessagePerform(
                action = action,
                messageId = data.id,
                text = data.text,
                copy = copy,
                write = { clipboard.setText(AnnotatedString(it)) },
                onEvent = onEvent,
            )
        }
        val avatar: (@Composable () -> Unit)? =
            if (data.avatarName != null || data.avatarUrl != null) {
                { AIEMessageAvatar(data.avatarName) }
            } else {
                null
            }
        val note = data.footer?.takeIf { it.isNotEmpty() }
        val footer: (@Composable RowScope.() -> Unit)? =
            if (note == null && actions.isEmpty()) {
                null
            } else {
                {
                    AIEFlowRow(spacing = AIESpace.s1) {
                        if (note != null) {
                            Text(
                                note,
                                style = AIEType.xs.copy(fontWeight = FontWeight.Medium),
                                color = AIE.colors.mutedForeground,
                            )
                        }
                        if (actions.isNotEmpty()) {
                            AIEMessageActions(
                                actions = actions,
                                onAction = perform,
                                feedback = data.feedback,
                                copied = copy.copied,
                            )
                        }
                    }
                }
            }

        AIEMessage(
            role = data.role,
            modifier = modifier,
            avatar = avatar,
            header = data.header?.takeIf { it.isNotEmpty() },
            menu = actions,
            feedback = data.feedback,
            onAction = perform,
            footer = footer,
        ) {
            AIEMessageAttachments(
                attachments = data.attachments.orEmpty(),
                align = aieMessagePresentation(data).align,
                onOpen = { onEvent(aieMessageAttachmentOpenEvent(it.id)) },
            )
            aieChatPartGroups(parts).forEach { group ->
                key(group.key) {
                    if (group.trace) {
                        AIETrace(Modifier.fillMaxWidth()) {
                            group.parts.forEach { part ->
                                key(aieChatPartKey(part)) {
                                    AIEChatPart(part, onEvent = aieChatPartHandler(data.id, part, onEvent))
                                }
                            }
                        }
                    } else {
                        val part = group.parts.single()
                        AIEChatPart(
                            part = part,
                            role = data.role,
                            streaming = data.streaming == true && part == tail,
                            sources = sources,
                            onEvent = aieChatPartHandler(data.id, part, onEvent),
                        )
                    }
                }
            }
            if (thinking) AIEChatThinking()
            val error = data.errorText
            if (!error.isNullOrEmpty()) {
                AIEMessageError(error, onRetry = { onEvent(aieMessageErrorRetryEvent(data.id)) })
            }
        }
    }
}

// Data view.

/**
 * A whole chat drawn from data: the conversation, the latest suggestions and the composer, in a
 * 720 dp column.
 *
 * Give it a bounded height. It applies `imePadding` itself; the host handles the other insets and
 * must not pad for the keyboard again without consuming it.
 */
@Composable
fun AIEChatView(
    data: AIEChatData,
    onEvent: AIEEventHandler = {},
    modifier: Modifier = Modifier,
) {
    val presentation = aieChatPresentation(data)
    val colors = AIE.colors
    CompositionLocalProvider(LocalContentColor provides colors.foreground) {
        Column(
            modifier
                .fillMaxSize()
                .background(colors.background)
                .imePadding(),
        ) {
            val conversation = Modifier.weight(1f).fillMaxWidth()
            val empty = presentation.empty
            if (empty != null) {
                Box(conversation, contentAlignment = Alignment.TopCenter) {
                    AIEChatEmpty(empty.title, empty.description, Modifier.widthIn(max = AIESize.column))
                }
            } else {
                // Full width, so a drag in the margins of a wide screen scrolls too.
                AIEMessageScroller(
                    items = aieChatRows(data, presentation.thinking),
                    key = { it.key },
                    modifier = conversation.padding(top = AIESpace.s2),
                    autoScroll = true,
                    defaultPosition = AIEScrollPosition.LastAnchor,
                    isAnchor = { it.anchor },
                ) { row ->
                    Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.TopCenter) {
                        val column = Modifier
                            .widthIn(max = AIESize.column)
                            .fillMaxWidth()
                            .padding(horizontal = AIESpace.s4)
                        val message = row.message
                        if (message == null) {
                            AIEChatThinking(column)
                        } else {
                            AIEChatMessage(message, column, row.thinking, onEvent)
                        }
                    }
                }
            }
            Column(
                Modifier
                    .align(Alignment.CenterHorizontally)
                    .widthIn(max = AIESize.column)
                    .fillMaxWidth()
                    .padding(start = AIESpace.s4, top = AIESpace.s2, end = AIESpace.s4, bottom = AIESpace.s4),
                verticalArrangement = Arrangement.spacedBy(AIESpace.s2),
            ) {
                AIESuggestionView(
                    data = AIESuggestionData(presentation.suggestions),
                    onEvent = { onEvent(aieChatSuggestionEvent(it, data.messages.lastOrNull())) },
                )
                AIEPromptInputView(presentation.input, onEvent)
            }
        }
    }
}
