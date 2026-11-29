package aiux.elements.elements

import aiux.elements.foundation.AIEEvent
import aiux.elements.foundation.AIEEventHandler
import aiux.elements.icons.AIEIconName
import aiux.elements.model.AIEStackFrameData
import aiux.elements.model.AIEStackTraceData
import aiux.elements.primitives.AIEButton
import aiux.elements.primitives.AIEButtonSize
import aiux.elements.primitives.AIEButtonVariant
import aiux.elements.primitives.AIETraceCollapsible
import aiux.elements.primitives.AIETraceStatus
import aiux.elements.theme.AIE
import aiux.elements.theme.AIERadius
import aiux.elements.theme.AIESpace
import aiux.elements.theme.AIEType
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight

// Presentation: pure, no Compose.

data class AIEStackTracePresentation(
    val title: String,
    /** Always an error. */
    val status: AIETraceStatus = AIETraceStatus.Error,
)

/** `TypeError: message`, or just the message when the error has no type. */
internal fun aieStackTraceSummary(data: AIEStackTraceData): String =
    if (data.errorType.isNullOrEmpty()) data.message else "${data.errorType}: ${data.message}"

fun aieStackTracePresentation(data: AIEStackTraceData): AIEStackTracePresentation =
    AIEStackTracePresentation("Failed: ${aieStackTraceSummary(data)}")

/** `file:line:column` with the missing parts left out, or null when the frame has no file. */
internal fun aieStackFrameLocation(frame: AIEStackFrameData): String? {
    val file = frame.file
    if (file.isNullOrEmpty()) return null
    return listOfNotNull(file, frame.line?.toString(), frame.column?.toString()).joinToString(":")
}

/** Plain-text trace, used for copying when the data carries no raw text. */
fun aieFormatStackTrace(data: AIEStackTraceData): String {
    val lines = mutableListOf(aieStackTraceSummary(data))
    for (frame in data.frames) {
        val name = frame.functionName ?: "<anonymous>"
        val location = aieStackFrameLocation(frame)
        lines += if (location != null) "    at $name ($location)" else "    at $name"
    }
    return lines.joinToString("\n")
}

/** The raw text when the data has it, so copying returns exactly what the runtime produced. */
internal fun aieStackTraceCopyText(data: AIEStackTraceData): String =
    data.raw ?: aieFormatStackTrace(data)

/** Clicking a file reference emits the frame's file, line and column (missing parts omitted). */
internal fun aieStackFrameEvent(frame: AIEStackFrameData): AIEEvent =
    AIEEvent.of(
        "aiux.stacktrace.openFrame",
        "file" to frame.file,
        "line" to frame.line,
        "column" to frame.column,
    )

// Slot components.

// SPEC: internal frames are dimmed.
private const val InternalFrameAlpha = 0.6f

/**
 * An error, closed by default. The copy button beside the trigger copies [copyText].
 * ```
 * AIEStackTrace("Failed: TypeError: boom", copyText = raw) {
 *     AIEStackTraceMessage("TypeError: boom")
 *     AIEStackFrames(frames)
 * }
 * ```
 */
@Composable
fun AIEStackTrace(
    title: String,
    copyText: String,
    modifier: Modifier = Modifier,
    defaultOpen: Boolean? = null,
    content: @Composable ColumnScope.() -> Unit,
) {
    AIETraceCollapsible(
        title = title,
        status = AIETraceStatus.Error,
        icon = AIEIconName.CircleX,
        defaultOpen = defaultOpen,
        modifier = modifier,
        trailing = { AIETraceCopyButton(label = "Copy stack trace") { copyText } },
        content = content,
    )
}

/** The full error text, not truncated. */
@Composable
fun AIEStackTraceMessage(text: String, modifier: Modifier = Modifier) {
    Text(
        text,
        modifier = modifier,
        color = AIE.colors.foreground,
        style = AIEType.sm.copy(fontWeight = FontWeight.Medium),
    )
}

/** Frames in monospace on a muted surface. Renders nothing without frames. */
@Composable
fun AIEStackFrames(
    frames: List<AIEStackFrameData>,
    modifier: Modifier = Modifier,
    onOpenFrame: (AIEStackFrameData) -> Unit = {},
) {
    if (frames.isEmpty()) return
    Column(
        modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(AIERadius.md))
            .background(AIE.colors.muted)
            .padding(AIESpace.s2)
            .semantics { contentDescription = "Stack frames" },
        verticalArrangement = Arrangement.spacedBy(AIESpace.s1),
    ) {
        frames.forEach { frame -> AIEStackFrameRow(frame, onOpenFrame) }
    }
}

@Composable
private fun AIEStackFrameRow(frame: AIEStackFrameData, onOpenFrame: (AIEStackFrameData) -> Unit) {
    val location = aieStackFrameLocation(frame)
    Column(
        Modifier
            .fillMaxWidth()
            .alpha(if (frame.internal == true) InternalFrameAlpha else 1f),
    ) {
        Text(
            frame.functionName ?: "<anonymous>",
            modifier = Modifier.fillMaxWidth(),
            color = AIE.colors.foreground,
            style = AIEType.monoXs,
        )
        if (location != null) {
            AIEButton(
                onClick = { onOpenFrame(frame) },
                variant = AIEButtonVariant.Link,
                size = AIEButtonSize.Xs,
            ) {
                Text(location, style = AIEType.monoXs)
            }
        }
    }
}

// Data view.

/** An error with its message and frames, closed unless `defaultOpen` says otherwise. */
@Composable
fun AIEStackTraceView(
    data: AIEStackTraceData,
    onEvent: AIEEventHandler = {},
    modifier: Modifier = Modifier,
) {
    val presentation = aieStackTracePresentation(data)
    AIEStackTrace(
        title = presentation.title,
        copyText = remember(data) { aieStackTraceCopyText(data) },
        modifier = modifier,
        defaultOpen = data.defaultOpen,
    ) {
        AIEStackTraceMessage(aieStackTraceSummary(data))
        AIEStackFrames(
            frames = data.frames,
            onOpenFrame = { frame -> onEvent(aieStackFrameEvent(frame)) },
        )
    }
}
