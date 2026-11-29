package aiux.elements.elements

import aiux.elements.foundation.AIEEvent
import aiux.elements.foundation.AIEEventHandler
import aiux.elements.icons.AIEIcon
import aiux.elements.icons.AIEIconName
import aiux.elements.markdown.AIEMarkdown
import aiux.elements.model.AIEReasoningData
import aiux.elements.primitives.AIESpinner
import aiux.elements.primitives.AIETraceCollapsible
import aiux.elements.primitives.AIETraceLine
import aiux.elements.primitives.AIETraceStatus
import aiux.elements.theme.AIE
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier

// Presentation: pure, no Compose.

data class AIEReasoningPresentation(
    val title: String,
    /** Running shimmers the title while the model is still thinking. */
    val status: AIETraceStatus,
)

/** "Thinking" while streaming, then "Thought" or "Thought for Ns" (whole seconds, at least 1). */
fun aieReasoningPresentation(streaming: Boolean, durationMs: Long?): AIEReasoningPresentation = when {
    streaming -> AIEReasoningPresentation("Thinking", AIETraceStatus.Running)
    durationMs == null -> AIEReasoningPresentation("Thought", AIETraceStatus.Done)
    else -> AIEReasoningPresentation("Thought for ${aieReasoningSeconds(durationMs)}s", AIETraceStatus.Done)
}

/** Half up, like the web twin's `Math.round`, and never below one second. */
internal fun aieReasoningSeconds(durationMs: Long): Long = maxOf(1L, (durationMs + 500) / 1000)

/** Text that is not blank is shown. Without it, only a streaming reasoning shows, as a plain line. */
internal fun aieReasoningHasText(data: AIEReasoningData): Boolean = data.text.isNotBlank()

/** Open while streaming, closed after, unless the wire sets `defaultOpen`. The reader's toggle wins. */
internal fun aieReasoningAutoOpen(data: AIEReasoningData): Boolean =
    data.defaultOpen ?: (data.streaming == true)

/** Taps on markdown links; the host decides what to open. */
internal fun aieReasoningLinkEvent(url: String): AIEEvent = AIEEvent.of("aiux.link.open", "url" to url)

// Slot components.

/**
 * Reasoning as a trace row with its text inside. Streaming shows a spinner; done shows a check.
 * ```
 * AIEReasoning("Thinking", streaming = true) { AIEMarkdown(text) }
 * ```
 * @param autoOpen open state until the reader toggles; their choice wins afterwards.
 */
@Composable
fun AIEReasoning(
    title: String,
    streaming: Boolean,
    modifier: Modifier = Modifier,
    autoOpen: Boolean = streaming,
    content: @Composable ColumnScope.() -> Unit,
) {
    AIETraceCollapsible(
        title = title,
        icon = { AIEReasoningIcon(streaming) },
        status = if (streaming) AIETraceStatus.Running else AIETraceStatus.Done,
        automaticOpen = autoOpen,
        modifier = modifier,
        content = content,
    )
}

@Composable
private fun AIEReasoningIcon(streaming: Boolean) {
    if (streaming) AIESpinner() else AIEIcon(AIEIconName.CircleCheck)
}

// Data view.

/**
 * Reasoning drawn from data. Text is markdown. With no text, a streaming reasoning shows a plain
 * "Thinking" line and anything else renders nothing.
 */
@Composable
fun AIEReasoningView(
    data: AIEReasoningData,
    onEvent: AIEEventHandler = {},
    modifier: Modifier = Modifier,
) {
    val streaming = data.streaming == true
    val hasText = aieReasoningHasText(data)
    if (!hasText && !streaming) return

    val presentation = aieReasoningPresentation(streaming, data.durationMs)
    if (!hasText) {
        AIETraceLine(
            title = presentation.title,
            icon = { AIEReasoningIcon(true) },
            status = presentation.status,
            modifier = modifier,
        )
        return
    }

    AIEReasoning(
        title = presentation.title,
        streaming = streaming,
        modifier = modifier,
        autoOpen = aieReasoningAutoOpen(data),
    ) {
        AIEMarkdown(
            text = data.text,
            streaming = streaming,
            color = AIE.colors.mutedForeground,
            onLink = { url -> onEvent(aieReasoningLinkEvent(url)) },
        )
    }
}
