package aiux.elements.elements

import aiux.elements.foundation.AIEEvent
import aiux.elements.foundation.AIEEventHandler
import aiux.elements.foundation.rememberReduceMotion
import aiux.elements.icons.AIEIcon
import aiux.elements.icons.AIEIconName
import aiux.elements.markdown.AIEMarkdown
import aiux.elements.model.AIEAlign
import aiux.elements.model.AIEAttachmentData
import aiux.elements.model.AIEFeedback
import aiux.elements.model.AIEMessageAction
import aiux.elements.model.AIEMessageData
import aiux.elements.model.AIEMessageRole
import aiux.elements.model.AIESourceData
import aiux.elements.primitives.AIEAttachment
import aiux.elements.primitives.AIEAttachmentGroup
import aiux.elements.primitives.AIEAttachmentSize
import aiux.elements.primitives.AIEBubble
import aiux.elements.primitives.AIEBubbleVariant
import aiux.elements.primitives.AIEButton
import aiux.elements.primitives.AIEButtonSize
import aiux.elements.primitives.AIEButtonVariant
import aiux.elements.primitives.AIEFlowRow
import aiux.elements.primitives.AIEMenu
import aiux.elements.primitives.AIEMenuGroup
import aiux.elements.primitives.AIEMenuItem
import aiux.elements.primitives.AIEMessageRow
import aiux.elements.theme.AIE
import aiux.elements.theme.AIEMotion
import aiux.elements.theme.AIESize
import aiux.elements.theme.AIESpace
import aiux.elements.theme.AIEType
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalClipboardManager
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.onLongClick
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.font.FontWeight
import kotlinx.coroutines.delay

// Presentation: pure, no Compose.

data class AIEMessagePresentation(
    val align: AIEAlign,
    val variant: AIEBubbleVariant,
    /** Footer and context menu actions, in order, without repeats. */
    val actions: List<AIEMessageAction>,
    /** False when there is no text and none is on its way. */
    val bubble: Boolean,
)

/** The reader's messages are muted bubbles at the end; everything else is plain text at the start. */
fun aieMessagePresentation(data: AIEMessageData): AIEMessagePresentation {
    val user = data.role == AIEMessageRole.USER
    return AIEMessagePresentation(
        align = aieMessageAlign(data.role),
        variant = if (user) AIEBubbleVariant.Muted else AIEBubbleVariant.Ghost,
        actions = data.actions.orEmpty().distinct(),
        bubble = data.text.isNotEmpty() || data.streaming == true,
    )
}

private fun aieMessageAlign(role: AIEMessageRole): AIEAlign =
    if (role == AIEMessageRole.USER) AIEAlign.END else AIEAlign.START

/** The first character of the name, or an empty string. */
internal fun aieMessageInitial(name: String?): String {
    val trimmed = name?.trim().orEmpty()
    if (trimmed.isEmpty()) return ""
    return String(Character.toChars(trimmed.codePointAt(0))).uppercase()
}

internal fun aieMessageActionLabel(action: AIEMessageAction): String = when (action) {
    AIEMessageAction.COPY -> "Copy"
    AIEMessageAction.RETRY -> "Retry response"
    AIEMessageAction.GOOD -> "Good response"
    AIEMessageAction.BAD -> "Bad response"
    AIEMessageAction.EDIT -> "Edit"
}

private fun aieMessageActionIcon(action: AIEMessageAction): AIEIconName = when (action) {
    AIEMessageAction.COPY -> AIEIconName.Copy
    AIEMessageAction.RETRY -> AIEIconName.RotateCcw
    AIEMessageAction.GOOD -> AIEIconName.ThumbsUp
    AIEMessageAction.BAD -> AIEIconName.ThumbsDown
    AIEMessageAction.EDIT -> AIEIconName.Pencil
}

/** Whether a feedback action is on, or null for actions that are not toggles. */
internal fun aieMessageActionSelected(action: AIEMessageAction, feedback: AIEFeedback?): Boolean? =
    when (action) {
        AIEMessageAction.GOOD -> feedback == AIEFeedback.GOOD
        AIEMessageAction.BAD -> feedback == AIEFeedback.BAD
        AIEMessageAction.COPY, AIEMessageAction.RETRY, AIEMessageAction.EDIT -> null
    }

/** The long-press menu: the same actions as the footer. */
internal fun aieMessageMenu(actions: List<AIEMessageAction>, feedback: AIEFeedback?): List<AIEMenuGroup> =
    listOf(
        AIEMenuGroup(
            items = actions.map {
                AIEMenuItem(
                    id = it.name,
                    label = aieMessageActionLabel(it),
                    icon = aieMessageActionIcon(it),
                    selected = aieMessageActionSelected(it, feedback),
                )
            },
        ),
    )

internal fun aieMessageActionEvent(action: AIEMessageAction, messageId: String): AIEEvent {
    val id = "messageId" to messageId
    return when (action) {
        AIEMessageAction.COPY -> AIEEvent.of("aiux.message.copy", id)
        AIEMessageAction.RETRY -> AIEEvent.of("aiux.message.retry", id)
        AIEMessageAction.EDIT -> AIEEvent.of("aiux.message.edit", id)
        AIEMessageAction.GOOD -> AIEEvent.of("aiux.message.feedback", id, "value" to "good")
        AIEMessageAction.BAD -> AIEEvent.of("aiux.message.feedback", id, "value" to "bad")
    }
}

internal fun aieMessageErrorRetryEvent(messageId: String): AIEEvent =
    AIEEvent.of("aiux.error.retry", "messageId" to messageId)

internal fun aieMessageAttachmentOpenEvent(attachmentId: String): AIEEvent =
    AIEEvent.of("aiux.attachment.open", "attachmentId" to attachmentId)

internal fun aieMessageLinkEvent(url: String): AIEEvent = AIEEvent.of("aiux.link.open", "url" to url)

private val CitationLink = Regex("\\[([^\\[\\]]*)]\\(<?(?i:aiux-cite):([^\\s)>]+)>?[\\s)]")

/** Citation id to the text of its first link in [markdown]. One pass for the whole message. */
internal fun aieMessageCitationLabels(markdown: String): Map<String, String> = buildMap {
    for (match in CitationLink.findAll(markdown)) {
        val (label, id) = match.destructured
        if (id !in this) put(id, label)
    }
}

/** The link text of the citation [id] in [markdown]; shown when no source has that id. */
internal fun aieMessageCitationText(markdown: String, id: String): String =
    aieMessageCitationLabels(markdown)[id]?.takeIf { it.isNotEmpty() } ?: id

/** Only the assistant writes markdown; text from every other role is shown as written. */
internal fun aieMessageIsLiteral(role: AIEMessageRole): Boolean = role != AIEMessageRole.ASSISTANT

// Copy state.

/** Shows a check after a copy. Each press restarts the two seconds. */
@Stable
internal class AIEMessageCopyState {
    var presses: Int by mutableIntStateOf(0)
        private set
    var copied: Boolean by mutableStateOf(false)
        private set

    fun press() {
        presses++
        copied = true
    }

    fun expire() {
        copied = false
    }
}

/** Runs one action from the footer or the menu. Copy also writes [text] through [write]. */
internal fun aieMessagePerform(
    action: AIEMessageAction,
    messageId: String,
    text: String,
    copy: AIEMessageCopyState,
    write: (String) -> Unit,
    onEvent: AIEEventHandler,
) {
    if (action == AIEMessageAction.COPY) {
        write(text)
        copy.press()
    }
    onEvent(aieMessageActionEvent(action, messageId))
}

// Slot components.

private const val CopiedMillis = 2000L
private const val CaretDimmed = 0.2f

// A long file name truncates instead of filling the sideways row.
private val AttachmentMaxWidth = AIESpace.s16 * 4

/**
 * One message. A long press anywhere on it that nothing else handles opens [menu].
 * ```
 * AIEMessage(AIEMessageRole.ASSISTANT, menu = listOf(AIEMessageAction.COPY), onAction = ::run) {
 *     AIEMessageContent("Done.", AIEMessageRole.ASSISTANT)
 * }
 * ```
 * @param avatar drawn in a 32 dp circle; see [AIEMessageAvatar].
 * @param menu actions of the long-press menu; empty means no menu.
 */
@Composable
fun AIEMessage(
    role: AIEMessageRole,
    modifier: Modifier = Modifier,
    avatar: (@Composable () -> Unit)? = null,
    header: String? = null,
    menu: List<AIEMessageAction> = emptyList(),
    feedback: AIEFeedback? = null,
    onAction: (AIEMessageAction) -> Unit = {},
    footer: (@Composable RowScope.() -> Unit)? = null,
    content: @Composable ColumnScope.() -> Unit,
) {
    AIEMenu(
        modifier = modifier,
        groups = aieMessageMenu(menu, feedback),
        onSelect = { id -> onAction(AIEMessageAction.valueOf(id)) },
        trigger = { open ->
            AIEMessageRow(
                align = aieMessageAlign(role),
                modifier = if (menu.isEmpty()) Modifier else Modifier.messageLongPress(open),
                avatar = avatar,
                header = header,
                footer = footer,
                content = content,
            )
        },
    )
}

/** A long press that leaves the text and links inside readable one by one. */
@Composable
private fun Modifier.messageLongPress(onLongPress: () -> Unit): Modifier {
    val latest by rememberUpdatedState(onLongPress)
    val haptic = LocalHapticFeedback.current
    return pointerInput(haptic) {
        detectTapGestures(
            onLongPress = {
                haptic.performHapticFeedback(HapticFeedbackType.LongPress)
                latest()
            },
        )
    }.semantics {
        onLongClick(label = "Message actions") {
            latest()
            true
        }
    }
}

/** The initial of [name] on a muted circle. */
@Composable
fun AIEMessageAvatar(name: String?, modifier: Modifier = Modifier) {
    val colors = AIE.colors
    Box(
        modifier = modifier
            .fillMaxSize()
            .background(colors.muted)
            .clearAndSetSemantics { if (!name.isNullOrBlank()) contentDescription = name },
        contentAlignment = Alignment.Center,
    ) {
        Text(
            aieMessageInitial(name),
            style = AIEType.xs.copy(fontWeight = FontWeight.Medium),
            color = colors.mutedForeground,
        )
    }
}

/**
 * A sideways row of the message's files, at the end for a reader's message ([align]). Renders
 * nothing when there are none.
 */
@Composable
fun AIEMessageAttachments(
    attachments: List<AIEAttachmentData>,
    modifier: Modifier = Modifier,
    align: AIEAlign = AIEAlign.START,
    onOpen: (AIEAttachmentData) -> Unit = {},
) {
    if (attachments.isEmpty()) return
    if (align == AIEAlign.END) {
        // The group takes only the width its files need, so a short row sits at the end and a long one scrolls.
        Row(modifier.fillMaxWidth(), horizontalArrangement = Arrangement.End) {
            AIEAttachmentGroup { AIEMessageAttachmentItems(attachments, onOpen) }
        }
    } else {
        AIEAttachmentGroup(modifier) { AIEMessageAttachmentItems(attachments, onOpen) }
    }
}

@Composable
private fun RowScope.AIEMessageAttachmentItems(
    attachments: List<AIEAttachmentData>,
    onOpen: (AIEAttachmentData) -> Unit,
) {
    attachments.forEach { attachment ->
        key(attachment.id) {
            AIEAttachment(
                data = attachment,
                modifier = Modifier.widthIn(max = AttachmentMaxWidth).width(IntrinsicSize.Max),
                size = AIEAttachmentSize.Sm,
                onClick = { onOpen(attachment) },
            )
        }
    }
}

/**
 * The text in its bubble, with a caret while [streaming]. It is markdown unless [literal], which
 * is the default for every role but the assistant. In markdown, `aiux-cite:<id>` links become
 * citation buttons for the matching entry of [sources]; unknown ids stay plain text.
 */
@Composable
fun AIEMessageContent(
    text: String,
    role: AIEMessageRole,
    modifier: Modifier = Modifier,
    streaming: Boolean = false,
    sources: List<AIESourceData> = emptyList(),
    onLink: (String) -> Unit = {},
    onCitationOpen: (AIESourceData) -> Unit = {},
    literal: Boolean = aieMessageIsLiteral(role),
) {
    val user = role == AIEMessageRole.USER
    // Scanned once per text, and only if a citation has no source.
    val labels = remember(text) { lazy { aieMessageCitationLabels(text) } }
    val latestOpen by rememberUpdatedState(onCitationOpen)
    AIEBubble(
        modifier = modifier,
        variant = if (user) AIEBubbleVariant.Muted else AIEBubbleVariant.Ghost,
        align = aieMessageAlign(role),
    ) {
        Column(verticalArrangement = Arrangement.spacedBy(AIESpace.s2)) {
            if (text.isNotEmpty() && literal) {
                Text(text, color = AIE.colors.foreground, style = AIEType.sm)
            } else if (text.isNotEmpty()) {
                AIEMarkdown(
                    text = text,
                    streaming = streaming,
                    onLink = onLink,
                    citation = { id ->
                        val source = sources.firstOrNull { it.id == id }
                        if (source != null) {
                            AIEInlineCitation(listOf(source), onOpen = { latestOpen(it) })
                        } else {
                            val label = labels.value[id]?.takeIf { it.isNotEmpty() } ?: id
                            Text(label, style = AIEType.sm, maxLines = 1)
                        }
                    },
                )
            }
            if (streaming) StreamingCaret()
        }
    }
}

/** A blinking block after the text; steady under reduced motion. */
@Composable
private fun StreamingCaret() {
    val blink = if (rememberReduceMotion()) {
        Modifier
    } else {
        val alpha by rememberInfiniteTransition(label = "caret").animateFloat(
            initialValue = 1f,
            targetValue = CaretDimmed,
            animationSpec = infiniteRepeatable(tween(AIEMotion.base * 3), RepeatMode.Reverse),
            label = "alpha",
        )
        Modifier.graphicsLayer { this.alpha = alpha }
    }
    Box(
        blink
            .size(width = AIESpace.s2, height = AIESize.icon)
            .background(AIE.colors.foreground)
            .clearAndSetSemantics {},
    )
}

/** A destructive line with a way to try again. */
@Composable
fun AIEMessageError(
    errorText: String,
    modifier: Modifier = Modifier,
    onRetry: () -> Unit = {},
) {
    val destructive = AIE.colors.destructive
    Row(
        modifier = modifier,
        horizontalArrangement = Arrangement.spacedBy(AIESpace.s2),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        AIEIcon(AIEIconName.CircleAlert, tint = destructive)
        Text(
            errorText,
            modifier = Modifier
                .weight(1f, fill = false)
                .semantics { liveRegion = LiveRegionMode.Polite },
            style = AIEType.sm,
            color = destructive,
        )
        AIEButton(onClick = onRetry, variant = AIEButtonVariant.Outline, size = AIEButtonSize.Sm) {
            Text("Retry")
        }
    }
}

/**
 * Icon buttons for [actions]. The chosen feedback is filled and reads as selected; [copied] swaps
 * the copy icon for a check and announces "Copied".
 */
@Composable
fun AIEMessageActions(
    actions: List<AIEMessageAction>,
    onAction: (AIEMessageAction) -> Unit,
    modifier: Modifier = Modifier,
    feedback: AIEFeedback? = null,
    copied: Boolean = false,
) {
    AIEFlowRow(spacing = AIESpace.s1, modifier = modifier) {
        actions.forEach { action ->
            key(action) {
                val checked = action == AIEMessageAction.COPY && copied
                val on = aieMessageActionSelected(action, feedback)
                AIEButton(
                    onClick = { onAction(action) },
                    modifier = Modifier.semantics {
                        if (on != null) selected = on
                        if (action == AIEMessageAction.COPY) liveRegion = LiveRegionMode.Polite
                    },
                    variant = if (on == true) AIEButtonVariant.Secondary else AIEButtonVariant.Ghost,
                    size = AIEButtonSize.IconSm,
                    contentDescription = if (checked) "Copied" else aieMessageActionLabel(action),
                ) {
                    AIEIcon(
                        if (checked) AIEIconName.Check else aieMessageActionIcon(action),
                        tint = if (on == true) AIE.colors.foreground else AIE.colors.mutedForeground,
                    )
                }
            }
        }
    }
}

// Data view.

/**
 * A chat message drawn from data.
 *
 * @param sources targets of `aiux-cite:<id>` links in the text.
 * @param avatar replaces the initial, for example with the image at `data.avatarUrl`.
 */
@Composable
fun AIEMessageView(
    data: AIEMessageData,
    onEvent: AIEEventHandler = {},
    modifier: Modifier = Modifier,
    sources: List<AIESourceData> = emptyList(),
    avatar: (@Composable () -> Unit)? = null,
) {
    val presentation = aieMessagePresentation(data)
    // Keyed so the copied state never carries over to another message.
    key(data.id) {
        val copy = remember { AIEMessageCopyState() }
        val clipboard = LocalClipboardManager.current
        LaunchedEffect(copy.presses) {
            if (copy.presses > 0) {
                delay(CopiedMillis)
                copy.expire()
            }
        }
        val perform = { action: AIEMessageAction ->
            aieMessagePerform(
                action = action,
                messageId = data.id,
                text = data.text,
                copy = copy,
                write = { clipboard.setText(AnnotatedString(it)) },
                onEvent = onEvent,
            )
        }

        val initial: (@Composable () -> Unit)? =
            if (data.avatarName != null || data.avatarUrl != null) {
                { AIEMessageAvatar(data.avatarName) }
            } else {
                null
            }
        val note = data.footer?.takeIf { it.isNotEmpty() }
        val footer: (@Composable RowScope.() -> Unit)? =
            if (note == null && presentation.actions.isEmpty()) {
                null
            } else {
                {
                    AIEFlowRow(spacing = AIESpace.s2) {
                        if (note != null) {
                            Text(
                                note,
                                style = AIEType.xs.copy(fontWeight = FontWeight.Medium),
                                color = AIE.colors.mutedForeground,
                            )
                        }
                        if (presentation.actions.isNotEmpty()) {
                            AIEMessageActions(
                                actions = presentation.actions,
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
            avatar = avatar ?: initial,
            header = data.header?.takeIf { it.isNotEmpty() },
            menu = presentation.actions,
            feedback = data.feedback,
            onAction = perform,
            footer = footer,
        ) {
            AIEMessageAttachments(
                attachments = data.attachments.orEmpty(),
                align = presentation.align,
                onOpen = { onEvent(aieMessageAttachmentOpenEvent(it.id)) },
            )
            if (presentation.bubble) {
                AIEMessageContent(
                    text = data.text,
                    role = data.role,
                    streaming = data.streaming == true,
                    sources = sources,
                    onLink = { onEvent(aieMessageLinkEvent(it)) },
                    onCitationOpen = { onEvent(aieSourceOpenEvent(it)) },
                )
            }
            val error = data.errorText
            if (!error.isNullOrEmpty()) {
                AIEMessageError(error, onRetry = { onEvent(aieMessageErrorRetryEvent(data.id)) })
            }
        }
    }
}
