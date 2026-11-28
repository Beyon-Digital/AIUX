package aiux.gallery

import aiux.elements.elements.AIEChainOfThoughtView
import aiux.elements.elements.AIEChatView
import aiux.elements.elements.AIECheckpointView
import aiux.elements.elements.AIEConfirmationView
import aiux.elements.elements.AIEContextView
import aiux.elements.elements.AIEFileTreeView
import aiux.elements.elements.AIEInlineCitationView
import aiux.elements.elements.AIEMessageView
import aiux.elements.elements.AIEModelSelectorView
import aiux.elements.elements.AIEPlanView
import aiux.elements.elements.AIEPromptInputView
import aiux.elements.elements.AIEQueueView
import aiux.elements.elements.AIEReasoningView
import aiux.elements.elements.AIESourcesView
import aiux.elements.elements.AIEStackTraceView
import aiux.elements.elements.AIESubagentView
import aiux.elements.elements.AIESuggestionView
import aiux.elements.elements.AIETaskView
import aiux.elements.elements.AIETerminalView
import aiux.elements.elements.AIETestResultsView
import aiux.elements.elements.AIEToolView
import aiux.elements.foundation.AIEEventHandler
import aiux.elements.foundation.AIEJson
import aiux.elements.model.AIEChainOfThoughtData
import aiux.elements.model.AIEChatData
import aiux.elements.model.AIECheckpointData
import aiux.elements.model.AIEConfirmationData
import aiux.elements.model.AIEContextData
import aiux.elements.model.AIEFileTreeData
import aiux.elements.model.AIEInlineCitationData
import aiux.elements.model.AIEMessageData
import aiux.elements.model.AIEModelSelectorData
import aiux.elements.model.AIEPlanData
import aiux.elements.model.AIEPromptInputData
import aiux.elements.model.AIEQueueData
import aiux.elements.model.AIEReasoningData
import aiux.elements.model.AIESourcesData
import aiux.elements.model.AIEStackTraceData
import aiux.elements.model.AIESubagentData
import aiux.elements.model.AIESuggestionData
import aiux.elements.model.AIETaskData
import aiux.elements.model.AIETerminalData
import aiux.elements.model.AIETestResultsData
import aiux.elements.model.AIEToolData
import android.content.res.AssetManager
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import kotlinx.serialization.KSerializer
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive

/** One fixture case: its name and a way to draw it. */
class GalleryCase(
    val name: String,
    val content: @Composable (onEvent: AIEEventHandler, modifier: Modifier) -> Unit,
)

/** One element of the gallery. [id] is the fixture file name and the deep link value. */
class GalleryElement(
    val id: String,
    val title: String,
    /** Fills the screen and shows one case at a time. */
    val fullScreen: Boolean = false,
    private val decode: (JsonElement) -> @Composable (AIEEventHandler, Modifier) -> Unit,
) {
    /** The cases of `assets/elements/<id>.json`, in file order. */
    fun cases(assets: AssetManager): List<GalleryCase> {
        val json = assets.open("elements/$id.json").bufferedReader().use { it.readText() }
        return AIEJson.parseToJsonElement(json).jsonObject.getValue("cases").jsonArray.map {
            val case = it.jsonObject
            GalleryCase(case.getValue("name").jsonPrimitive.content, decode(case.getValue("data")))
        }
    }
}

private fun <T> element(
    id: String,
    title: String,
    serializer: KSerializer<T>,
    fullScreen: Boolean = false,
    view: @Composable (T, AIEEventHandler, Modifier) -> Unit,
) = GalleryElement(id, title, fullScreen) { json ->
    val data = AIEJson.decodeFromJsonElement(serializer, json)
    val content: @Composable (AIEEventHandler, Modifier) -> Unit = { onEvent, modifier ->
        view(data, onEvent, modifier)
    }
    content
}

val galleryElements: List<GalleryElement> = listOf(
    element("chain-of-thought", "Chain of thought", AIEChainOfThoughtData.serializer()) { data, _, modifier ->
        AIEChainOfThoughtView(data, modifier)
    },
    element("chat", "Chat", AIEChatData.serializer(), fullScreen = true) { data, onEvent, modifier ->
        AIEChatView(data, onEvent, modifier)
    },
    element("checkpoint", "Checkpoint", AIECheckpointData.serializer()) { data, onEvent, modifier ->
        AIECheckpointView(data, onEvent, modifier)
    },
    element("confirmation", "Confirmation", AIEConfirmationData.serializer()) { data, onEvent, modifier ->
        AIEConfirmationView(data, onEvent, modifier)
    },
    element("context", "Context", AIEContextData.serializer()) { data, onEvent, modifier ->
        AIEContextView(data, onEvent, modifier)
    },
    element("file-tree", "File tree", AIEFileTreeData.serializer()) { data, onEvent, modifier ->
        AIEFileTreeView(data, onEvent, modifier)
    },
    element("inline-citation", "Inline citation", AIEInlineCitationData.serializer()) { data, onEvent, modifier ->
        AIEInlineCitationView(data, onEvent, modifier)
    },
    element("message", "Message", AIEMessageData.serializer()) { data, onEvent, modifier ->
        AIEMessageView(data, onEvent, modifier)
    },
    element("model-selector", "Model selector", AIEModelSelectorData.serializer()) { data, onEvent, modifier ->
        AIEModelSelectorView(data, onEvent, modifier)
    },
    element("plan", "Plan", AIEPlanData.serializer()) { data, onEvent, modifier ->
        AIEPlanView(data, onEvent, modifier)
    },
    element("prompt-input", "Prompt input", AIEPromptInputData.serializer()) { data, onEvent, modifier ->
        AIEPromptInputView(data, onEvent, modifier)
    },
    element("queue", "Queue", AIEQueueData.serializer()) { data, onEvent, modifier ->
        AIEQueueView(data, onEvent, modifier)
    },
    element("reasoning", "Reasoning", AIEReasoningData.serializer()) { data, onEvent, modifier ->
        AIEReasoningView(data, onEvent, modifier)
    },
    element("sources", "Sources", AIESourcesData.serializer()) { data, onEvent, modifier ->
        AIESourcesView(data, onEvent, modifier)
    },
    element("stack-trace", "Stack trace", AIEStackTraceData.serializer()) { data, onEvent, modifier ->
        AIEStackTraceView(data, onEvent, modifier)
    },
    element("subagent", "Subagent", AIESubagentData.serializer()) { data, onEvent, modifier ->
        AIESubagentView(data, onEvent, modifier)
    },
    element("suggestion", "Suggestion", AIESuggestionData.serializer()) { data, onEvent, modifier ->
        AIESuggestionView(data, onEvent, modifier)
    },
    element("task", "Task", AIETaskData.serializer()) { data, onEvent, modifier ->
        AIETaskView(data, onEvent, modifier)
    },
    element("terminal", "Terminal", AIETerminalData.serializer()) { data, onEvent, modifier ->
        AIETerminalView(data, onEvent, modifier)
    },
    element("test-results", "Test results", AIETestResultsData.serializer()) { data, onEvent, modifier ->
        AIETestResultsView(data, onEvent, modifier)
    },
    element("tool", "Tool", AIEToolData.serializer()) { data, onEvent, modifier ->
        AIEToolView(data, onEvent, modifier)
    },
)
