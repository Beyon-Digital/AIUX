package aiux.elements

import aiux.elements.foundation.AIEJson
import aiux.elements.model.AIEChatData
import aiux.elements.model.AIEChatPartData
import aiux.elements.model.AIEChainOfThoughtData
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
import aiux.elements.model.AIESourceData
import aiux.elements.model.AIESourcesData
import aiux.elements.model.AIEStackTraceData
import aiux.elements.model.AIESubagentData
import aiux.elements.model.AIESuggestionData
import aiux.elements.model.AIETaskData
import aiux.elements.model.AIETerminalData
import aiux.elements.model.AIETestResultsData
import aiux.elements.model.AIEToolData
import aiux.elements.model.AIEToolState
import aiux.elements.model.AIEAttachmentData
import aiux.elements.model.AIEMessageRole
import aiux.elements.model.AIEStepStatus
import aiux.elements.model.AIETerminalStatus
import kotlinx.serialization.KSerializer
import kotlinx.serialization.decodeFromString
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import java.io.File
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertIs
import kotlin.test.assertNull
import kotlin.test.assertTrue
import kotlin.test.fail

class AIEDataTest {

    private fun <T> decoder(serializer: KSerializer<T>): (JsonElement) -> Unit =
        { element -> AIEJson.decodeFromJsonElement(serializer, element) }

    /** Fixture file stem (kebab-case element name) to the model that decodes it. */
    private val decoders: Map<String, (JsonElement) -> Unit> = mapOf(
        "attachment" to decoder(AIEAttachmentData.serializer()),
        "chain-of-thought" to decoder(AIEChainOfThoughtData.serializer()),
        "checkpoint" to decoder(AIECheckpointData.serializer()),
        "confirmation" to decoder(AIEConfirmationData.serializer()),
        "context" to decoder(AIEContextData.serializer()),
        "file-tree" to decoder(AIEFileTreeData.serializer()),
        "inline-citation" to decoder(AIEInlineCitationData.serializer()),
        "message" to decoder(AIEMessageData.serializer()),
        "model-selector" to decoder(AIEModelSelectorData.serializer()),
        "plan" to decoder(AIEPlanData.serializer()),
        "prompt-input" to decoder(AIEPromptInputData.serializer()),
        "queue" to decoder(AIEQueueData.serializer()),
        "reasoning" to decoder(AIEReasoningData.serializer()),
        "source" to decoder(AIESourceData.serializer()),
        "sources" to decoder(AIESourcesData.serializer()),
        "stack-trace" to decoder(AIEStackTraceData.serializer()),
        "subagent" to decoder(AIESubagentData.serializer()),
        "suggestion" to decoder(AIESuggestionData.serializer()),
        "task" to decoder(AIETaskData.serializer()),
        "terminal" to decoder(AIETerminalData.serializer()),
        "test-results" to decoder(AIETestResultsData.serializer()),
        "tool" to decoder(AIEToolData.serializer()),
        "chat" to decoder(AIEChatData.serializer()),
        "chat-part" to decoder(AIEChatPartData.serializer()),
    )

    /** Walks up from the module directory to the repo root that holds design/fixtures/elements. */
    private fun findFixtureDir(): File? {
        var dir: File? = File(System.getProperty("user.dir")).absoluteFile
        while (dir != null) {
            val candidate = File(dir, "design/fixtures/elements")
            if (candidate.isDirectory) return candidate
            dir = dir.parentFile
        }
        return null
    }

    @Test
    fun decodesEveryFixtureCase() {
        val dir = findFixtureDir() ?: return
        val files = dir.listFiles { f -> f.isFile && f.extension == "json" }?.sortedBy { it.name }.orEmpty()
        for (file in files) {
            val decode = decoders[file.nameWithoutExtension]
                ?: fail("No data model registered for fixture ${file.name}")
            // Shapes: {"cases":[{"name":..,"data":{..}}]}, a bare array, or a single object.
            val root = AIEJson.parseToJsonElement(file.readText())
            val payloads: List<JsonElement> = when {
                root is JsonObject && root["cases"] is JsonArray ->
                    (root["cases"] as JsonArray).map { (it as JsonObject)["data"] ?: it }
                root is JsonArray -> root.toList()
                else -> listOf(root)
            }
            payloads.forEachIndexed { index, payload ->
                try {
                    decode(payload)
                } catch (e: Exception) {
                    fail("${file.name}[$index] failed to decode: ${e.message}")
                }
            }
        }
    }

    @Test
    fun unknownEnumValueCoercesToDefault() {
        val tool = AIEJson.decodeFromString<AIEToolData>(
            """{"id":"t1","name":"search","state":"not-a-state"}""",
        )
        assertEquals(AIEToolState.INPUT_STREAMING, tool.state)

        val chat = AIEJson.decodeFromString<AIEChatData>("""{"status":"bogus"}""")
        assertNull(chat.status)

        val message = AIEJson.decodeFromString<AIEMessageData>(
            """{"id":"m1","role":"robot","text":"hi"}""",
        )
        assertEquals(AIEMessageRole.ASSISTANT, message.role)

        val terminal = AIEJson.decodeFromString<AIETerminalData>("""{"output":"x","status":"weird"}""")
        assertEquals(AIETerminalStatus.RUNNING, terminal.status)

        val step = AIEJson.decodeFromString<AIEChatPartData.Subagent>(
            """{"id":"s","name":"a","status":"nope"}""",
        )
        assertEquals(AIEStepStatus.PENDING, step.status)
    }

    @Test
    fun unknownPartTypeDecodesToUnsupported() {
        val chat = AIEJson.decodeFromString<AIEChatData>(
            """{"messages":[{"id":"m1","role":"assistant","parts":[
                {"type":"hologram","id":"h1","payload":{"x":1}},
                {"type":"text","id":"t1","text":"hello"}
            ]}]}""",
        )
        val parts = chat.messages.single().parts.orEmpty()
        assertEquals(2, parts.size)
        assertEquals("hologram", assertIs<AIEChatPartData.Unsupported>(parts[0]).type)
        assertEquals("hello", assertIs<AIEChatPartData.Text>(parts[1]).text)
    }

    @Test
    fun missingPartTypeDecodesToUnsupported() {
        val part = AIEJson.decodeFromString<AIEChatPartData>("""{"id":"x"}""")
        assertIs<AIEChatPartData.Unsupported>(part)
    }

    @Test
    fun toolPartKeepsUnknownFieldsIgnoredAndUnknownPayloadsRaw() {
        val part = AIEJson.decodeFromString<AIEChatPartData>(
            """{"type":"tool","id":"c1","name":"grep","state":"output-available",
                "input":{"q":"x"},"output":[1,2],"extra":true,
                "approval":{"id":"a1","title":"Run?"}}""",
        )
        val tool = assertIs<AIEChatPartData.Tool>(part)
        assertEquals(AIEToolState.OUTPUT_AVAILABLE, tool.state)
        assertEquals("x", tool.input!!.jsonObject["q"]!!.jsonPrimitive.content)
        assertEquals("a1", tool.approval!!.id)
        assertTrue(tool.output is JsonArray)
    }

    @Test
    fun requiredArraysDefaultToEmptyAndOptionalsToNull() {
        val source = AIEJson.decodeFromString<AIESourcesData>("{}")
        assertTrue(source.sources.isEmpty())
        assertNull(source.defaultOpen)
    }
}
