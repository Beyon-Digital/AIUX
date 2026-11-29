package aiux.elements

import aiux.elements.elements.AIEChatEmptyState
import aiux.elements.elements.AIEChatThinkingPlace
import aiux.elements.elements.aieChatCitedSources
import aiux.elements.elements.aieChatMessageData
import aiux.elements.elements.aieChatPartGroups
import aiux.elements.elements.aieChatPartHandler
import aiux.elements.elements.aieChatSuggestionEvent
import aiux.elements.elements.aieMessageIsLiteral
import aiux.elements.elements.aieChatPartKey
import aiux.elements.elements.aieChatPartVisible
import aiux.elements.elements.aieChatParts
import aiux.elements.elements.aieChatPresentation
import aiux.elements.elements.aieChatRows
import aiux.elements.elements.aieMessageActionEvent
import aiux.elements.elements.aieMessageErrorRetryEvent
import aiux.elements.elements.toData
import aiux.elements.foundation.AIEEvent
import aiux.elements.foundation.AIEJson
import aiux.elements.model.AIEChainOfThoughtData
import aiux.elements.model.AIEChatData
import aiux.elements.model.AIEChatMessageData
import aiux.elements.model.AIEChatPartData
import aiux.elements.model.AIEChatStatus
import aiux.elements.model.AIECheckpointData
import aiux.elements.model.AIEAttachmentData
import aiux.elements.model.AIEStackFrameData
import aiux.elements.model.AIEConfirmationData
import aiux.elements.model.AIEContextData
import aiux.elements.model.AIEFileTreeData
import aiux.elements.model.AIEInlineCitationData
import aiux.elements.model.AIEMessageAction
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
import kotlinx.serialization.KSerializer
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

class AIEChatTest {

    private val cases = AIEFixtures.load("chat", AIEChatData.serializer())

    private data class Expected(
        /** Row keys in order; anchors are marked with `*`. */
        val rows: List<String>,
        val thinking: AIEChatThinkingPlace? = null,
        val empty: AIEChatEmptyState? = null,
        val status: AIEChatStatus,
    )

    private val expected = mapOf(
        "empty" to Expected(
            rows = emptyList(),
            empty = AIEChatEmptyState("Start a conversation", "Ask about your code, tests or deployments."),
            status = AIEChatStatus.READY,
        ),
        "streaming" to Expected(
            rows = listOf("m1*", "m2"),
            thinking = AIEChatThinkingPlace("m2"),
            status = AIEChatStatus.STREAMING,
        ),
        "conversation" to Expected(rows = listOf("m1*", "m2"), status = AIEChatStatus.READY),
        "error" to Expected(rows = listOf("m1*", "m2"), status = AIEChatStatus.ERROR),
        "unicode" to Expected(rows = listOf("m1*", "m2"), status = AIEChatStatus.READY),
    )

    private val user = AIEChatMessageData("u", AIEMessageRole.USER, "Hello")
    private val tool = AIEChatPartData.Tool("t", "grep")
    private val reasoning = AIEChatPartData.Reasoning("r", "Because")
    private val text = AIEChatPartData.Text("x", "Done")

    @Test
    fun expectationsCoverEveryFixtureCase() {
        assertEquals(cases.keys, expected.keys)
    }

    @Test
    fun everyFixtureCaseHasItsRowsThinkingAndEmptyState() {
        cases.forEach { (name, data) ->
            val presentation = aieChatPresentation(data)
            val rows = aieChatRows(data, presentation.thinking)
            val actual = Expected(
                rows = rows.map { it.key + if (it.anchor) "*" else "" },
                thinking = presentation.thinking,
                empty = presentation.empty,
                status = presentation.input.status!!,
            )
            assertEquals(expected.getValue(name), actual, name)
            assertEquals(
                presentation.thinking?.messageId,
                rows.firstOrNull { it.thinking }?.message?.id,
                name,
            )
        }
    }

    @Test
    fun waitingOnAReplyShowsAThinkingRow() {
        listOf(AIEChatStatus.SUBMITTED, AIEChatStatus.STREAMING).forEach { status ->
            val data = AIEChatData(listOf(user), status = status)
            val presentation = aieChatPresentation(data)
            assertEquals(AIEChatThinkingPlace(), presentation.thinking)
            val rows = aieChatRows(data, presentation.thinking)
            assertEquals(listOf(false, true), rows.map { it.thinking })
            assertNull(rows.last().message)
        }
        val first = aieChatPresentation(AIEChatData(status = AIEChatStatus.SUBMITTED))
        assertEquals(AIEChatThinkingPlace(), first.thinking)
        assertNull(first.empty)
    }

    @Test
    fun thinkingEndsWithContentOrAnError() {
        fun thinking(reply: AIEChatMessageData) =
            aieChatPresentation(AIEChatData(listOf(user, reply), status = AIEChatStatus.STREAMING)).thinking
        val reply = AIEChatMessageData("a", streaming = true)
        assertEquals(AIEChatThinkingPlace("a"), thinking(reply))
        val hidden = listOf(AIEChatPartData.Unsupported("chart"), AIEChatPartData.Reasoning("r", "  "))
        assertEquals(AIEChatThinkingPlace("a"), thinking(reply.copy(parts = hidden)))
        assertNull(thinking(reply.copy(parts = listOf(tool))))
        assertNull(thinking(reply.copy(text = "Hi")))
        assertNull(thinking(reply.copy(errorText = "Failed")))
    }

    @Test
    fun emptyStateFallsBackToDefaultCopyAndSendableInput() {
        val presentation = aieChatPresentation(AIEChatData())
        assertEquals(AIEChatEmptyState("Start a conversation", "Send a message to begin."), presentation.empty)
        assertEquals(AIEPromptInputData(), presentation.input)
    }

    @Test
    fun inputStatusWinsOverChatStatus() {
        val data = AIEChatData(
            input = AIEPromptInputData(status = AIEChatStatus.READY),
            status = AIEChatStatus.STREAMING,
        )
        assertEquals(AIEChatStatus.READY, aieChatPresentation(data).input.status)
    }

    @Test
    fun onlyTheLatestMessagesSuggestionsSitAboveTheInput() {
        fun suggestion(id: String) =
            AIEChatPartData.Suggestion(id, listOf(AIESuggestionItemData(id, id)))
        val data = AIEChatData(
            listOf(
                AIEChatMessageData("a", parts = listOf(suggestion("old"))),
                AIEChatMessageData("b", parts = listOf(text, suggestion("one"), suggestion("two"))),
            ),
        )
        assertEquals(listOf("one", "two"), aieChatPresentation(data).suggestions.map { it.id })
        // A message holding only suggestions draws nothing, so it gets no row.
        assertEquals(listOf("b"), aieChatRows(data, thinking = null).map { it.key })
    }

    @Test
    fun repeatedMessageIdsStillGiveUniqueRowKeys() {
        val data = AIEChatData(listOf(user, user, user))
        assertEquals(listOf("u", "u#2", "u#3"), aieChatRows(data, thinking = null).map { it.key })
    }

    @Test
    fun plainTextFollowsThePartsUnlessTheyHoldText() {
        val message = AIEChatMessageData("a", text = "After", parts = listOf(tool))
        assertEquals(listOf(tool, AIEChatPartData.Text("a-text", "After")), aieChatParts(message))
        assertEquals(listOf(text), aieChatParts(message.copy(parts = listOf(text))))
        assertEquals(emptyList(), aieChatParts(AIEChatMessageData("a", text = "")))
    }

    @Test
    fun neighbouringTracePartsShareAColumnAndHiddenPartsDoNotSplitIt() {
        val groups = aieChatPartGroups(
            listOf(
                tool,
                AIEChatPartData.Unsupported("chart"),
                reasoning,
                text,
                AIEChatPartData.Checkpoint("c", "Saved"),
                AIEChatPartData.Task("k", "Search"),
            ),
        )
        assertEquals(
            listOf(true to 2, false to 1, false to 1, true to 1),
            groups.map { it.trace to it.parts.size },
        )
        assertEquals(listOf("tool:t", "text:x", "checkpoint:c", "task:k"), groups.map { it.key })
        assertEquals("unsupported:chart", aieChatPartKey(AIEChatPartData.Unsupported("chart")))
    }

    @Test
    fun emptyPartsAreHidden() {
        listOf(
            AIEChatPartData.Text("x", ""),
            AIEChatPartData.Reasoning("r", ""),
            AIEChatPartData.Sources("s"),
            AIEChatPartData.InlineCitation("i"),
            AIEChatPartData.Queue("q"),
            AIEChatPartData.FileTree("f"),
            AIEChatPartData.Suggestion("g"),
            AIEChatPartData.Unsupported("chart"),
        ).forEach { assertEquals(false, aieChatPartVisible(it), it.toString()) }
        assertEquals(true, aieChatPartVisible(AIEChatPartData.Reasoning("r", "", streaming = true)))
    }

    @Test
    fun citationsResolveAgainstSourcesAndCitationParts() {
        fun source(id: String) = AIESourceData(id, "https://example.com/$id")
        val parts = listOf(
            AIEChatPartData.Sources("s", listOf(source("a"))),
            text,
            AIEChatPartData.InlineCitation("i", sources = listOf(source("b"))),
        )
        assertEquals(listOf("a", "b"), aieChatCitedSources(parts).map { it.id })
    }

    @Test
    fun footerAndErrorEventsCarryTheOriginatingMessageId() {
        val reply = cases.getValue("conversation").messages.last()
        val data = aieChatMessageData(reply)
        assertEquals(reply.parts!!.filterIsInstance<AIEChatPartData.Text>().single().text, data.text)
        assertEquals(
            AIEEvent.of("aiux.message.retry", "messageId" to "m2"),
            aieMessageActionEvent(AIEMessageAction.RETRY, data.id),
        )
        val failed = aieChatMessageData(cases.getValue("error").messages.last())
        assertEquals(
            AIEEvent.of("aiux.error.retry", "messageId" to "m2"),
            aieMessageErrorRetryEvent(failed.id),
        )
    }

    @Test
    fun copyTextJoinsEveryTextPart() {
        val message = AIEChatMessageData("a", parts = listOf(text, tool, AIEChatPartData.Text("y", "Next")))
        assertEquals("Done\n\nNext", aieChatMessageData(message).text)
    }

    @Test
    fun everyPartEventCarriesItsMessageAndPartIds() {
        val events = mutableListOf<AIEEvent>()
        val checkpoint = AIEChatPartData.Checkpoint("c1", "Saved")
        aieChatPartHandler("m1", checkpoint, events::add)(
            AIEEvent.of("aiux.checkpoint.restore", "checkpointId" to "c1"),
        )
        val terminal = AIEChatPartData.Terminal("t1", output = "ok")
        aieChatPartHandler("m1", terminal, events::add)(AIEEvent.of("aiux.terminal.clear"))
        assertEquals(
            listOf(
                AIEEvent.of("aiux.checkpoint.restore", "checkpointId" to "c1", "messageId" to "m1", "partId" to "c1"),
                AIEEvent.of("aiux.terminal.clear", "messageId" to "m1", "partId" to "t1"),
            ),
            events,
        )
    }

    @Test
    fun partIdsNeverReplaceWhatAnEventAlreadyHolds() {
        val event = AIEEvent.of("aiux.error.retry", "messageId" to "own")
        assertEquals(
            AIEEvent.of("aiux.error.retry", "messageId" to "own", "partId" to "p"),
            event.fromPart("other", "p"),
        )
        assertEquals(event, event.fromPart("", null))
    }

    @Test
    fun aSuggestionNamesThePartThatOfferedIt() {
        fun suggestion(id: String) = AIEChatPartData.Suggestion(id, listOf(AIESuggestionItemData("$id-1", id)))
        val message = AIEChatMessageData("m", parts = listOf(suggestion("a"), suggestion("b")))
        val pressed = AIEEvent.of("aiux.suggestion.select", "suggestionId" to "b-1", "prompt" to "b")
        assertEquals(
            AIEEvent.of(
                "aiux.suggestion.select",
                "suggestionId" to "b-1", "prompt" to "b", "messageId" to "m", "partId" to "b",
            ),
            aieChatSuggestionEvent(pressed, message),
        )
        assertEquals(pressed, aieChatSuggestionEvent(pressed, null))
    }

    @Test
    fun onlyTheAssistantWritesMarkdown() {
        assertEquals(
            listOf(AIEMessageRole.USER, AIEMessageRole.SYSTEM),
            AIEMessageRole.entries.filter(::aieMessageIsLiteral).sortedBy { it != AIEMessageRole.USER },
        )
    }

    @Test
    fun fractionalNumbersRoundInsteadOfBlankingTheElement() {
        fun part(json: String) = AIEJson.decodeFromString(AIEChatPartData.serializer(), json)
        val reasoning = part("""{"type":"reasoning","id":"r","text":"hm","durationMs":1200.5}""")
        assertEquals(1201, (reasoning as AIEChatPartData.Reasoning).durationMs)
        val terminal = part("""{"type":"terminal","id":"t","output":"x","exitCode":1.0}""")
        assertEquals(1, (terminal as AIEChatPartData.Terminal).exitCode)
        val context = part(
            """{"type":"context","id":"c","usedTokens":10.4,"maxTokens":100.0,"inputTokens":2.6,
                "outputTokens":1.2,"reasoningTokens":0.5,"cachedTokens":null}""",
        ) as AIEChatPartData.Context
        assertEquals(
            listOf<Long?>(10, 100, 3, 1, 1, null),
            with(context) {
                listOf(usedTokens, maxTokens, inputTokens, outputTokens, reasoningTokens, cachedTokens)
            },
        )
        val subagent = part("""{"type":"subagent","id":"s","name":"a","durationMs":4999.9}""")
        assertEquals(5000, (subagent as AIEChatPartData.Subagent).durationMs)
    }

    @Test
    fun standaloneElementDataRoundsFractionalNumbersToo() {
        fun <T> decode(serializer: KSerializer<T>, json: String) = AIEJson.decodeFromString(serializer, json)
        val frame = decode(AIEStackFrameData.serializer(), """{"file":"a","line":3.0,"column":4.6}""")
        assertEquals(3 to 5, frame.line to frame.column)
        val results = decode(
            AIETestResultsData.serializer(),
            """{"durationMs":9.5,"suites":[{"name":"s","tests":[{"name":"t","durationMs":0.4}]}]}""",
        )
        assertEquals(10, results.durationMs)
        assertEquals(0, results.suites.single().tests.single().durationMs)
        val file = decode(AIEAttachmentData.serializer(), """{"id":"f","name":"f","sizeBytes":1.5}""")
        assertEquals(2, file.sizeBytes)
    }

    /** Every element fixture, sent as a chat part, reaches its view with the same data. */
    @Test
    fun everyPartTypeKeepsItsElementData() {
        check("reasoning", AIEReasoningData.serializer()) { (it as AIEChatPartData.Reasoning).toData() }
        check("tool", AIEToolData.serializer()) { (it as AIEChatPartData.Tool).toData() }
        check("chain-of-thought", AIEChainOfThoughtData.serializer()) {
            (it as AIEChatPartData.ChainOfThought).toData()
        }
        check("checkpoint", AIECheckpointData.serializer()) { (it as AIEChatPartData.Checkpoint).toData() }
        check("confirmation", AIEConfirmationData.serializer()) { (it as AIEChatPartData.Confirmation).toData() }
        check("context", AIEContextData.serializer()) { (it as AIEChatPartData.Context).toData() }
        check("file-tree", AIEFileTreeData.serializer()) { (it as AIEChatPartData.FileTree).toData() }
        check("inline-citation", AIEInlineCitationData.serializer()) {
            (it as AIEChatPartData.InlineCitation).toData()
        }
        check("plan", AIEPlanData.serializer()) { (it as AIEChatPartData.Plan).toData() }
        check("queue", AIEQueueData.serializer()) { (it as AIEChatPartData.Queue).toData() }
        check("sources", AIESourcesData.serializer()) { (it as AIEChatPartData.Sources).toData() }
        check("stack-trace", AIEStackTraceData.serializer()) { (it as AIEChatPartData.StackTrace).toData() }
        check("subagent", AIESubagentData.serializer()) { (it as AIEChatPartData.Subagent).toData() }
        check("suggestion", AIESuggestionData.serializer()) { (it as AIEChatPartData.Suggestion).toData() }
        check("task", AIETaskData.serializer()) { (it as AIEChatPartData.Task).toData() }
        check("terminal", AIETerminalData.serializer()) { (it as AIEChatPartData.Terminal).toData() }
        check("test-results", AIETestResultsData.serializer()) { (it as AIEChatPartData.TestResults).toData() }
    }

    private fun <T> check(type: String, serializer: KSerializer<T>, convert: (AIEChatPartData) -> T) {
        AIEFixtures.load(type, JsonElement.serializer()).forEach { (name, json) ->
            val fields = json as JsonObject
            val wire = JsonObject(
                mapOf("id" to JsonPrimitive("part")) + fields + ("type" to JsonPrimitive(type)),
            )
            val part = AIEJson.decodeFromJsonElement(AIEChatPartData.serializer(), wire)
            // Payloads without their own id take the part's; the standalone decoder ignores it.
            assertEquals(AIEJson.decodeFromJsonElement(serializer, wire), convert(part), "$type: $name")
        }
    }
}
