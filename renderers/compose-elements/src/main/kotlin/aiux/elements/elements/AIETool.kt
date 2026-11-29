package aiux.elements.elements

import aiux.elements.code.AIECodeBlock
import aiux.elements.code.AIECodeBlockSize
import aiux.elements.foundation.AIEEvent
import aiux.elements.foundation.AIEEventHandler
import aiux.elements.icons.AIEIconName
import aiux.elements.model.AIEToolData
import aiux.elements.model.AIEToolState
import aiux.elements.primitives.AIEButton
import aiux.elements.primitives.AIEButtonSize
import aiux.elements.primitives.AIEButtonVariant
import aiux.elements.primitives.AIEItem
import aiux.elements.primitives.AIETraceCollapsible
import aiux.elements.primitives.AIETraceLine
import aiux.elements.primitives.AIETraceStatus
import aiux.elements.primitives.aiePerformConfirmHaptic
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.Saver
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.unit.dp
import kotlinx.serialization.ExperimentalSerializationApi
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonPrimitive

// Presentation: pure, no Compose.

data class AIEToolPresentation(
    val title: String,
    /** Done (the plain line) once the call has settled, and while it waits for approval. */
    val status: AIETraceStatus = AIETraceStatus.Done,
)

/** Title and trace status for a tool call. `data.title` replaces the derived title. */
fun aieToolPresentation(data: AIEToolData): AIEToolPresentation {
    val name = data.name
    fun line(derived: String, status: AIETraceStatus = AIETraceStatus.Done) =
        AIEToolPresentation(data.title ?: derived, status)

    val running = line("Running $name", AIETraceStatus.Running)
    val failed = line("Failed to run $name", AIETraceStatus.Error)

    return when (data.state) {
        AIEToolState.INPUT_STREAMING, AIEToolState.INPUT_AVAILABLE ->
            if (data.streaming == false) failed else running
        // The approval title is the question being asked, so it beats `data.title`.
        AIEToolState.APPROVAL_REQUESTED ->
            AIEToolPresentation(data.approval?.title ?: data.title ?: "Run $name?")
        AIEToolState.APPROVAL_RESPONDED -> running
        AIEToolState.OUTPUT_AVAILABLE -> line("Ran $name")
        AIEToolState.OUTPUT_ERROR -> failed
        AIEToolState.OUTPUT_DENIED -> line("Denied $name")
    }
}

/** A call is expandable only once it has output or an error. `0`, `""` and `false` are output. */
internal fun aieToolHasResult(data: AIEToolData): Boolean =
    data.output.isPresent() || !data.errorText.isNullOrEmpty()

private fun JsonElement?.isPresent(): Boolean = this != null && this != JsonNull

internal data class AIEToolCode(val code: String, val language: String)

@OptIn(ExperimentalSerializationApi::class)
private val PrettyJson = Json {
    prettyPrint = true
    prettyPrintIndent = "  "
}

/** Strings show as text, everything else as indented JSON. */
internal fun aieToolCode(value: JsonElement): AIEToolCode =
    if (value is JsonPrimitive && value.isString) {
        AIEToolCode(value.content, "text")
    } else {
        AIEToolCode(PrettyJson.encodeToString(JsonElement.serializer(), value), "json")
    }

// Slot components.

// SPEC: code blocks scroll beyond 256.
private val ToolCodeMaxHeight = 256.dp

/**
 * One tool call as a trace row, closed until the reader opens it.
 * ```
 * AIETool("Ran read_file") { AIEToolContent(input = input, output = output) }
 * AIETool("Running read_file", status = AIETraceStatus.Running, collapsible = false)
 * ```
 * @param collapsible false renders a plain line: no trigger, and [content] is never composed.
 * @param autoOpen open state until the reader toggles; their choice wins afterwards.
 */
@Composable
fun AIETool(
    title: String,
    modifier: Modifier = Modifier,
    status: AIETraceStatus = AIETraceStatus.Done,
    collapsible: Boolean = true,
    autoOpen: Boolean = false,
    content: @Composable ColumnScope.() -> Unit = {},
) {
    if (collapsible) {
        AIETraceCollapsible(
            title = title,
            status = status,
            icon = AIEIconName.Terminal,
            automaticOpen = autoOpen,
            modifier = modifier,
            content = content,
        )
    } else {
        AIETraceLine(title = title, status = status, icon = AIEIconName.Terminal, modifier = modifier)
    }
}

/** The input, output and error blocks, in that order. Place inside [AIETool]. */
@Composable
fun ColumnScope.AIEToolContent(
    input: JsonElement? = null,
    output: JsonElement? = null,
    errorText: String? = null,
) {
    AIEToolInput(input)
    AIEToolOutput(output, errorText)
}

/** Renders nothing without input. */
@Composable
fun AIEToolInput(input: JsonElement?, modifier: Modifier = Modifier) {
    if (input == null || input == JsonNull) return
    ToolCodeBlock("Input", remember(input) { aieToolCode(input) }, modifier)
}

/** The output block, then the error block. Renders nothing when there is neither. */
@Composable
fun AIEToolOutput(output: JsonElement?, errorText: String? = null, modifier: Modifier = Modifier) {
    if (output != null && output != JsonNull) {
        ToolCodeBlock("Output", remember(output) { aieToolCode(output) }, modifier)
    }
    if (!errorText.isNullOrEmpty()) {
        ToolCodeBlock("Error", AIEToolCode(errorText, "text"), modifier, destructive = true)
    }
}

@Composable
private fun ToolCodeBlock(
    title: String,
    block: AIEToolCode,
    modifier: Modifier,
    destructive: Boolean = false,
) {
    AIECodeBlock(
        code = block.code,
        language = block.language,
        modifier = modifier,
        title = title,
        wrap = true,
        size = AIECodeBlockSize.Sm,
        destructive = destructive,
        maxHeight = ToolCodeMaxHeight,
    )
}

// Approval.

/** Latches after the first decision, so one approval is resolved at most once. */
@Stable
internal class AIEToolApprovalState(initiallyPressed: Boolean = false) {
    var pressed: Boolean by mutableStateOf(initiallyPressed)
        private set

    fun resolve(approvalId: String, approved: Boolean, onEvent: AIEEventHandler, haptic: () -> Unit) {
        if (pressed) return
        pressed = true
        if (approved) haptic()
        onEvent(
            AIEEvent.of(
                "aiux.approval.resolve",
                "approvalId" to approvalId,
                "decision" to if (approved) "approved" else "rejected",
            ),
        )
    }

    companion object {
        val Saver: Saver<AIEToolApprovalState, Boolean> =
            Saver(save = { it.pressed }, restore = { AIEToolApprovalState(it) })
    }
}

internal fun aieToolApprovalId(data: AIEToolData): String = data.approval?.id ?: data.id

/** "Tool: <name>" on its own line, then the approval's description. */
internal fun aieToolApprovalDescription(toolName: String?, description: String?): String? =
    listOfNotNull(toolName?.let { "Tool: $it" }, description?.takeIf { it.isNotEmpty() })
        .joinToString("\n")
        .ifEmpty { null }

/**
 * Approve or deny a call. Both buttons disable after one press. The reader must see what they
 * approve, so pass [toolName] and [input] for a tool call.
 *
 * @param approvalId echoed back as `approvalId`; a new id enables the buttons again.
 * @param toolName named above [description].
 * @param input shown in a code block above the buttons.
 */
@Composable
fun AIEToolApproval(
    approvalId: String,
    title: String,
    modifier: Modifier = Modifier,
    description: String? = null,
    toolName: String? = null,
    input: JsonElement? = null,
    onEvent: AIEEventHandler = {},
) {
    key(approvalId) {
        val state = rememberSaveable(saver = AIEToolApprovalState.Saver) { AIEToolApprovalState() }
        val view = LocalView.current
        fun resolve(approved: Boolean) =
            state.resolve(approvalId, approved, onEvent) { aiePerformConfirmHaptic(view) }

        AIEItem(
            title = title,
            modifier = modifier,
            description = aieToolApprovalDescription(toolName, description),
            icon = AIEIconName.Terminal,
            details = if (input == null || input == JsonNull) null else { { AIEToolInput(input) } },
        ) {
            AIEButton(
                onClick = { resolve(false) },
                variant = AIEButtonVariant.Outline,
                size = AIEButtonSize.Sm,
                enabled = !state.pressed,
            ) { Text("Deny") }
            AIEButton(
                onClick = { resolve(true) },
                size = AIEButtonSize.Sm,
                enabled = !state.pressed,
            ) { Text("Approve") }
        }
    }
}

// Data view.

/** A tool call drawn from data. */
@Composable
fun AIEToolView(
    data: AIEToolData,
    onEvent: AIEEventHandler = {},
    modifier: Modifier = Modifier,
) {
    val presentation = aieToolPresentation(data)
    // Keyed so the reader's open choice never carries over to another call.
    key(data.id) {
        if (data.state == AIEToolState.APPROVAL_REQUESTED) {
            AIEToolApproval(
                approvalId = aieToolApprovalId(data),
                title = presentation.title,
                modifier = modifier,
                description = data.approval?.description,
                toolName = data.name,
                input = data.input,
                onEvent = onEvent,
            )
        } else {
            AIETool(
                title = presentation.title,
                modifier = modifier,
                status = presentation.status,
                collapsible = aieToolHasResult(data),
                autoOpen = data.defaultOpen == true,
            ) {
                AIEToolContent(data.input, data.output, data.errorText)
            }
        }
    }
}
