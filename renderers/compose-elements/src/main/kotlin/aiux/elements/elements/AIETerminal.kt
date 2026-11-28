package aiux.elements.elements

import aiux.elements.code.AIECodeBlock
import aiux.elements.code.AIECodeBlockSize
import aiux.elements.foundation.AIEEvent
import aiux.elements.foundation.AIEEventHandler
import aiux.elements.icons.AIEIconName
import aiux.elements.model.AIETerminalData
import aiux.elements.model.AIETerminalStatus
import aiux.elements.primitives.AIEButton
import aiux.elements.primitives.AIEButtonSize
import aiux.elements.primitives.AIEButtonVariant
import aiux.elements.primitives.AIETraceCollapsible
import aiux.elements.primitives.AIETraceStatus
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalClipboardManager
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.delay

// Presentation: pure, no Compose.

data class AIETerminalPresentation(
    val title: String,
    /** Done (the plain line) once the command has finished successfully. */
    val status: AIETraceStatus = AIETraceStatus.Done,
)

/** Running shimmers; a non-zero exit code, or an error status, is destructive. */
fun aieTerminalPresentation(data: AIETerminalData): AIETerminalPresentation {
    val command = data.command ?: "command"
    val exitCode = data.exitCode
    return when {
        data.status == AIETerminalStatus.RUNNING ->
            AIETerminalPresentation("Running $command", AIETraceStatus.Running)
        exitCode != null && exitCode != 0 ->
            AIETerminalPresentation("$command exited with code $exitCode", AIETraceStatus.Error)
        data.status == AIETerminalStatus.ERROR ->
            AIETerminalPresentation("$command failed", AIETraceStatus.Error)
        else -> AIETerminalPresentation("Ran $command")
    }
}

/** Closed until output first arrives; `defaultOpen` from the data overrides that. */
internal fun aieTerminalHasOutput(data: AIETerminalData): Boolean = data.output.isNotEmpty()

/** Copied output is plain text: CSI sequences such as colour codes are removed. */
internal fun aieTerminalCopyText(output: String): String = output.replace(AnsiSequence, "")

internal fun aieTerminalClearEvent(): AIEEvent = AIEEvent.of("aiux.terminal.clear")

private val AnsiSequence = Regex("\u001B\\[[0-9;?]*[ -/]*[@-~]")

// Slot components.

// SPEC: code blocks scroll beyond 256.
private val TerminalMaxHeight = 256.dp
private const val CopiedMillis = 2000L

/**
 * Copies [text] and shows a check for two seconds, as the code block does. Icon-only, so [label]
 * names it for screen readers.
 */
@Composable
internal fun AIETraceCopyButton(text: String, label: String, enabled: Boolean = true) {
    val clipboard = LocalClipboardManager.current
    var presses by remember { mutableIntStateOf(0) }
    var copied by remember { mutableStateOf(false) }
    LaunchedEffect(presses) {
        if (presses > 0) {
            copied = true
            delay(CopiedMillis)
            copied = false
        }
    }
    AIEButton(
        onClick = {
            clipboard.setText(AnnotatedString(text))
            presses++
        },
        variant = AIEButtonVariant.Ghost,
        size = AIEButtonSize.IconXs,
        enabled = enabled,
        contentDescription = if (copied) "Copied" else label,
        icon = if (copied) AIEIconName.Check else AIEIconName.Copy,
    ) {}
}

/**
 * A command and its output, closed until there is output. [trailing] buttons sit beside the
 * trigger: copy, then clear when [onClear] is set.
 * ```
 * AIETerminal("Ran git status", copyText = "M  src/app.ts") { AIETerminalOutput(output, running = false) }
 * ```
 */
@Composable
fun AIETerminal(
    title: String,
    modifier: Modifier = Modifier,
    status: AIETraceStatus = AIETraceStatus.Done,
    automaticOpen: Boolean = false,
    defaultOpen: Boolean? = null,
    copyText: String = "",
    onClear: (() -> Unit)? = null,
    content: @Composable ColumnScope.() -> Unit,
) {
    AIETraceCollapsible(
        title = title,
        status = status,
        icon = AIEIconName.Terminal,
        automaticOpen = automaticOpen,
        defaultOpen = defaultOpen,
        modifier = modifier,
        trailing = {
            AIETraceCopyButton(text = copyText, label = "Copy output", enabled = copyText.isNotEmpty())
            if (onClear != null) {
                AIEButton(
                    onClick = onClear,
                    variant = AIEButtonVariant.Ghost,
                    size = AIEButtonSize.IconXs,
                    icon = AIEIconName.Trash2,
                    contentDescription = "Clear output",
                ) {}
            }
        },
        content = content,
    )
}

/**
 * ANSI output in a wrapping block. It scrolls within 256 dp and, while [running], follows the end.
 * The code block has no maxHeight of its own, so the scroll container owns the height.
 */
@Composable
fun AIETerminalOutput(output: String, running: Boolean, modifier: Modifier = Modifier) {
    val scroll = rememberScrollState()
    LaunchedEffect(output, running) {
        if (running) {
            // Wait for this frame's layout so maxValue includes the new output.
            withFrameNanos { }
            scroll.scrollTo(scroll.maxValue)
        }
    }
    AIECodeBlock(
        code = output,
        language = "ansi",
        modifier = modifier.heightIn(max = TerminalMaxHeight).verticalScroll(scroll),
        wrap = true,
        size = AIECodeBlockSize.Sm,
        showCopy = false,
    )
}

// Data view.

/** A command and its output drawn from data. Clear is always offered. */
@Composable
fun AIETerminalView(
    data: AIETerminalData,
    onEvent: AIEEventHandler = {},
    modifier: Modifier = Modifier,
) {
    val presentation = aieTerminalPresentation(data)
    AIETerminal(
        title = presentation.title,
        modifier = modifier,
        status = presentation.status,
        automaticOpen = aieTerminalHasOutput(data),
        defaultOpen = data.defaultOpen,
        copyText = aieTerminalCopyText(data.output),
        onClear = { onEvent(aieTerminalClearEvent()) },
    ) {
        if (aieTerminalHasOutput(data)) {
            AIETerminalOutput(output = data.output, running = data.status == AIETerminalStatus.RUNNING)
        }
    }
}
