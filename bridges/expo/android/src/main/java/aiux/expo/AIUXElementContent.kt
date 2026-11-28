package aiux.expo

import aiux.elements.elements.*
import aiux.elements.foundation.AIEEventHandler
import aiux.elements.foundation.AIEJson
import aiux.elements.model.*
import android.util.Log
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import kotlinx.serialization.KSerializer

/**
 * The one switch from element id to `AIE<Name>Data` and `AIE<Name>View`.
 * Ids come from `design/elements.json`; a test keeps this list complete.
 */
@Composable
internal fun AIUXElementContent(
    element: String,
    propsJson: String,
    onEvent: AIEEventHandler,
    modifier: Modifier,
) {
    when (element) {
        "chain-of-thought" -> Decoded(element, propsJson, AIEChainOfThoughtData.serializer()) { AIEChainOfThoughtView(it, modifier) }
        "chat" -> Decoded(element, propsJson, AIEChatData.serializer()) { AIEChatView(it, onEvent, modifier) }
        "checkpoint" -> Decoded(element, propsJson, AIECheckpointData.serializer()) { AIECheckpointView(it, onEvent, modifier) }
        "confirmation" -> Decoded(element, propsJson, AIEConfirmationData.serializer()) { AIEConfirmationView(it, onEvent, modifier) }
        "context" -> Decoded(element, propsJson, AIEContextData.serializer()) { AIEContextView(it, onEvent, modifier) }
        "file-tree" -> Decoded(element, propsJson, AIEFileTreeData.serializer()) { AIEFileTreeView(it, onEvent, modifier) }
        "inline-citation" -> Decoded(element, propsJson, AIEInlineCitationData.serializer()) { AIEInlineCitationView(it, onEvent, modifier) }
        "message" -> Decoded(element, propsJson, AIEMessageData.serializer()) { AIEMessageView(it, onEvent, modifier) }
        "model-selector" -> Decoded(element, propsJson, AIEModelSelectorData.serializer()) { AIEModelSelectorView(it, onEvent, modifier) }
        "plan" -> Decoded(element, propsJson, AIEPlanData.serializer()) { AIEPlanView(it, onEvent, modifier) }
        "prompt-input" -> Decoded(element, propsJson, AIEPromptInputData.serializer()) { AIEPromptInputView(it, onEvent, modifier) }
        "queue" -> Decoded(element, propsJson, AIEQueueData.serializer()) { AIEQueueView(it, onEvent, modifier) }
        "reasoning" -> Decoded(element, propsJson, AIEReasoningData.serializer()) { AIEReasoningView(it, onEvent, modifier) }
        "sources" -> Decoded(element, propsJson, AIESourcesData.serializer()) { AIESourcesView(it, onEvent, modifier) }
        "stack-trace" -> Decoded(element, propsJson, AIEStackTraceData.serializer()) { AIEStackTraceView(it, onEvent, modifier) }
        "subagent" -> Decoded(element, propsJson, AIESubagentData.serializer()) { AIESubagentView(it, onEvent, modifier) }
        "suggestion" -> Decoded(element, propsJson, AIESuggestionData.serializer()) { AIESuggestionView(it, onEvent, modifier) }
        "task" -> Decoded(element, propsJson, AIETaskData.serializer()) { AIETaskView(it, onEvent, modifier) }
        "terminal" -> Decoded(element, propsJson, AIETerminalData.serializer()) { AIETerminalView(it, onEvent, modifier) }
        "test-results" -> Decoded(element, propsJson, AIETestResultsData.serializer()) { AIETestResultsView(it, onEvent, modifier) }
        "tool" -> Decoded(element, propsJson, AIEToolData.serializer()) { AIEToolView(it, onEvent, modifier) }
        else -> Log.w(TAG, "Unknown element: $element")
    }
}

/** Unreadable data draws nothing and is logged. */
@Composable
private fun <T> Decoded(
    element: String,
    propsJson: String,
    serializer: KSerializer<T>,
    content: @Composable (T) -> Unit,
) {
    val data = remember(element, propsJson) {
        runCatching { AIEJson.decodeFromString(serializer, propsJson) }
            .onFailure { Log.w(TAG, "$element: invalid data", it) }
            .getOrNull()
    }
    if (data != null) content(data)
}

private const val TAG = "AIUXElement"
