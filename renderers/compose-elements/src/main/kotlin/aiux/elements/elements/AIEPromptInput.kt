package aiux.elements.elements

import aiux.elements.foundation.AIEEvent
import aiux.elements.foundation.AIEEventHandler
import aiux.elements.icons.AIEIcon
import aiux.elements.icons.AIEIconName
import aiux.elements.model.AIEAttachmentData
import aiux.elements.model.AIEChatStatus
import aiux.elements.model.AIEPromptInputData
import aiux.elements.primitives.AIEAttachment
import aiux.elements.primitives.AIEAttachmentGroup
import aiux.elements.primitives.AIEAttachmentSize
import aiux.elements.primitives.AIEButton
import aiux.elements.primitives.AIEButtonSize
import aiux.elements.primitives.AIEButtonVariant
import aiux.elements.primitives.AIEInputGroup
import aiux.elements.primitives.aiePerformConfirmHaptic
import aiux.elements.theme.AIESpace
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.Saver
import androidx.compose.runtime.saveable.listSaver
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.TextRange
import androidx.compose.ui.text.input.TextFieldValue

// Presentation: pure, no Compose.

/** What the trailing button does. */
enum class AIEPromptInputSubmitState { Send, Sending, Stop }

data class AIEPromptInputPresentation(
    val placeholder: String,
    val submit: AIEPromptInputSubmitState,
)

private const val DefaultPlaceholder = "Send a message"

fun aiePromptInputPresentation(data: AIEPromptInputData): AIEPromptInputPresentation =
    AIEPromptInputPresentation(
        placeholder = data.placeholder ?: DefaultPlaceholder,
        submit = aiePromptInputSubmitState(data.status),
    )

/** `ready`, `error` and a missing status can send. */
internal fun aiePromptInputSubmitState(status: AIEChatStatus?): AIEPromptInputSubmitState =
    when (status) {
        AIEChatStatus.SUBMITTED -> AIEPromptInputSubmitState.Sending
        AIEChatStatus.STREAMING -> AIEPromptInputSubmitState.Stop
        AIEChatStatus.READY, AIEChatStatus.ERROR, null -> AIEPromptInputSubmitState.Send
    }

/** Sending needs an enabled, idle composer and either some text or an attachment. */
internal fun aiePromptInputCanSend(data: AIEPromptInputData, text: String): Boolean =
    data.disabled != true &&
        aiePromptInputSubmitState(data.status) == AIEPromptInputSubmitState.Send &&
        (text.isNotBlank() || !data.attachments.isNullOrEmpty())

internal fun aiePromptInputSendEvent(data: AIEPromptInputData, text: String): AIEEvent =
    AIEEvent.of(
        "aiux.composer.send",
        "text" to text.trim(),
        "attachmentIds" to data.attachments.orEmpty().map { it.id },
        "modelId" to data.modelSelector?.selectedModelId,
        "effortId" to data.modelSelector?.selectedEffortId,
    )

internal fun aiePromptInputChangeEvent(text: String): AIEEvent =
    AIEEvent.of("aiux.composer.change", "text" to text)

internal fun aiePromptInputCancelEvent(): AIEEvent = AIEEvent.of("aiux.composer.cancel")

internal fun aiePromptInputAttachEvent(): AIEEvent = AIEEvent.of("aiux.composer.attach")

internal fun aiePromptInputRemoveEvent(attachmentId: String): AIEEvent =
    AIEEvent.of("aiux.composer.attachment.remove", "attachmentId" to attachmentId)

// Draft state.

private fun draftOf(text: String) = TextFieldValue(text, TextRange(text.length))

/**
 * The draft. It starts from the host's value and keeps the reader's edits until the host sends a
 * different value.
 */
@Stable
internal class AIEPromptDraftState(
    initial: TextFieldValue,
    private var hostValue: String?,
) {
    var value: TextFieldValue by mutableStateOf(initial)
        private set

    constructor(hostValue: String?) : this(draftOf(hostValue.orEmpty()), hostValue)

    /** A new host value replaces the draft; null or an unchanged value leaves it alone. */
    fun sync(host: String?) {
        if (host == hostValue) return
        hostValue = host
        // An echo of what is already typed must not move the cursor.
        if (host != null && host != value.text) value = draftOf(host)
    }

    /** Cursor and composition changes are stored; only text changes are reported. */
    fun change(next: TextFieldValue, onEvent: AIEEventHandler) {
        val edited = next.text != value.text
        value = next
        if (edited) onEvent(aiePromptInputChangeEvent(next.text))
    }

    /** Emits the send event and clears the draft. Does nothing when sending is not allowed. */
    fun send(data: AIEPromptInputData, onEvent: AIEEventHandler, haptic: () -> Unit) {
        if (!aiePromptInputCanSend(data, value.text)) return
        val event = aiePromptInputSendEvent(data, value.text)
        // Cleared first, so a second press cannot send the same draft.
        value = draftOf("")
        haptic()
        onEvent(event)
    }

    companion object {
        val Saver: Saver<AIEPromptDraftState, Any> = listSaver(
            save = { listOf(it.value.text, it.value.selection.start, it.value.selection.end, it.hostValue) },
            restore = {
                AIEPromptDraftState(
                    TextFieldValue(it[0] as String, TextRange(it[1] as Int, it[2] as Int)),
                    it[3] as String?,
                )
            },
        )
    }
}

// Slot components.

// A long file name truncates instead of filling the sideways row.
private val AttachmentMaxWidth = AIESpace.s16 * 4

/**
 * The composer: attachments above an auto-growing text area, [tools] and the send button below.
 * Hardware Enter sends and Shift+Enter adds a line; the on-screen keyboard's return adds a line.
 * ```
 * AIEPromptInput(draft, { draft = it }, onSend = send) {
 *     AIEPromptInputAttachButton(onClick = pick)
 * }
 * ```
 * @param canSend gates both the button and the Enter key.
 * @param attachments content of the sideways row above the text, or null for none.
 * @param tools start of the bottom bar; it takes the width the send button leaves.
 */
@Composable
fun AIEPromptInput(
    value: TextFieldValue,
    onValueChange: (TextFieldValue) -> Unit,
    onSend: () -> Unit,
    modifier: Modifier = Modifier,
    status: AIEChatStatus? = null,
    placeholder: String = DefaultPlaceholder,
    enabled: Boolean = true,
    canSend: Boolean = enabled && value.text.isNotBlank(),
    onStop: () -> Unit = {},
    attachments: (@Composable RowScope.() -> Unit)? = null,
    tools: @Composable RowScope.() -> Unit = {},
) {
    val submit = aiePromptInputSubmitState(status)
    val blockStart: (@Composable () -> Unit)? =
        attachments?.let { content -> { AIEAttachmentGroup(content = content) } }

    AIEInputGroup(
        value = value,
        onValueChange = onValueChange,
        onSubmit = { if (canSend && submit == AIEPromptInputSubmitState.Send) onSend() },
        modifier = modifier,
        placeholder = placeholder,
        enabled = enabled,
        blockStart = blockStart,
    ) {
        Row(
            modifier = Modifier.weight(1f),
            horizontalArrangement = Arrangement.spacedBy(AIESpace.s1),
            verticalAlignment = Alignment.CenterVertically,
            content = tools,
        )
        AIEPromptInputSubmit(submit, canSend, onSend = onSend, onStop = onStop)
    }
}

/** One attachment tile. The remove button is hidden when [onRemove] is null. */
@Composable
fun AIEPromptInputAttachment(
    data: AIEAttachmentData,
    modifier: Modifier = Modifier,
    onRemove: (() -> Unit)? = null,
) {
    AIEAttachment(
        data = data,
        modifier = modifier.widthIn(max = AttachmentMaxWidth).width(IntrinsicSize.Max),
        size = AIEAttachmentSize.Sm,
        onRemove = onRemove,
    )
}

/** Asks the host to pick files. */
@Composable
fun AIEPromptInputAttachButton(
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
) {
    AIEButton(
        onClick = onClick,
        modifier = modifier,
        variant = AIEButtonVariant.Outline,
        size = AIEButtonSize.IconSm,
        enabled = enabled,
        contentDescription = "Attach files",
    ) { AIEIcon(AIEIconName.Plus) }
}

/** Send, a spinner while submitted, or Stop while streaming. */
@Composable
fun AIEPromptInputSubmit(
    submit: AIEPromptInputSubmitState,
    canSend: Boolean,
    onSend: () -> Unit,
    onStop: () -> Unit,
    modifier: Modifier = Modifier,
) {
    // Separate keys: focus and press state never carry from one button to the next.
    key(submit) {
        when (submit) {
            AIEPromptInputSubmitState.Send -> AIEButton(
                onClick = onSend,
                modifier = modifier,
                size = AIEButtonSize.IconSm,
                enabled = canSend,
                contentDescription = "Send",
            ) { AIEIcon(AIEIconName.ArrowUp) }

            AIEPromptInputSubmitState.Sending -> AIEButton(
                onClick = {},
                modifier = modifier,
                size = AIEButtonSize.IconSm,
                loading = true,
                contentDescription = "Sending",
            ) {}

            AIEPromptInputSubmitState.Stop -> AIEButton(
                onClick = onStop,
                modifier = modifier,
                size = AIEButtonSize.IconSm,
                contentDescription = "Stop",
            ) { AIEIcon(AIEIconName.Square) }
        }
    }
}

// Data view.

/**
 * The composer drawn from data. Apply `imePadding` outside.
 *
 * `data.value` sets the draft; the reader's edits stay until the host sends a different value.
 */
@Composable
fun AIEPromptInputView(
    data: AIEPromptInputData,
    onEvent: AIEEventHandler = {},
    modifier: Modifier = Modifier,
) {
    val presentation = aiePromptInputPresentation(data)
    val state = rememberSaveable(saver = AIEPromptDraftState.Saver) { AIEPromptDraftState(data.value) }
    LaunchedEffect(data.value) { state.sync(data.value) }

    val view = LocalView.current
    val enabled = data.disabled != true
    val attachments = data.attachments.orEmpty()
    val attachmentSlot: (@Composable RowScope.() -> Unit)? =
        if (attachments.isEmpty()) {
            null
        } else {
            {
                attachments.forEach { attachment ->
                    key(attachment.id) {
                        AIEPromptInputAttachment(
                            data = attachment,
                            onRemove = if (enabled) {
                                { onEvent(aiePromptInputRemoveEvent(attachment.id)) }
                            } else {
                                null
                            },
                        )
                    }
                }
            }
        }

    AIEPromptInput(
        value = state.value,
        onValueChange = { state.change(it, onEvent) },
        onSend = { state.send(data, onEvent) { aiePerformConfirmHaptic(view) } },
        modifier = modifier,
        status = data.status,
        placeholder = presentation.placeholder,
        enabled = enabled,
        canSend = aiePromptInputCanSend(data, state.value.text),
        onStop = { onEvent(aiePromptInputCancelEvent()) },
        attachments = attachmentSlot,
    ) {
        if (data.canAttach == true) {
            AIEPromptInputAttachButton(
                onClick = { onEvent(aiePromptInputAttachEvent()) },
                enabled = enabled,
            )
        }
        data.modelSelector?.let {
            AIEModelSelectorView(it, onEvent, Modifier.weight(1f, fill = false), enabled)
        }
    }
}
