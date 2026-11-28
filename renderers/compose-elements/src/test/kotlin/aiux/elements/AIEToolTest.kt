package aiux.elements

import aiux.elements.elements.AIEToolApprovalState
import aiux.elements.elements.AIEToolPresentation
import aiux.elements.elements.aieToolApprovalDescription
import aiux.elements.elements.aieToolApprovalId
import aiux.elements.elements.aieToolCode
import aiux.elements.elements.aieToolHasResult
import aiux.elements.elements.aieToolPresentation
import aiux.elements.foundation.AIEEvent
import aiux.elements.model.AIEToolApprovalData
import aiux.elements.model.AIEToolData
import aiux.elements.model.AIEToolState
import aiux.elements.primitives.AIETraceStatus
import androidx.compose.runtime.saveable.SaverScope
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

class AIEToolTest {

    private val cases = AIEFixtures.load("tool", AIEToolData.serializer())

    private data class Expected(val title: String, val status: AIETraceStatus, val expandable: Boolean)

    private val expected = mapOf(
        "input streaming" to Expected("Running search_files", AIETraceStatus.Running, false),
        "input available" to Expected("Running run_tests", AIETraceStatus.Running, false),
        "approval requested" to Expected("Delete dist/old.js?", AIETraceStatus.Done, false),
        "approval responded" to Expected("Running run_shell", AIETraceStatus.Running, false),
        "output available" to Expected("Ran read_file", AIETraceStatus.Done, true),
        "output error" to Expected("Failed to run fetch_url", AIETraceStatus.Error, true),
        "output denied" to Expected("Denied push_branch", AIETraceStatus.Done, false),
    )

    private fun tool(state: AIEToolState) = AIEToolData(id = "t", name = "grep", state = state)

    @Test
    fun expectationsCoverEveryFixtureCaseAndState() {
        assertEquals(cases.keys, expected.keys)
        assertEquals(AIEToolState.entries.toSet(), cases.values.map { it.state }.toSet())
    }

    @Test
    fun everyFixtureCaseHasItsTitleStatusAndShape() {
        cases.forEach { (name, data) ->
            val presentation = aieToolPresentation(data)
            val actual = Expected(presentation.title, presentation.status, aieToolHasResult(data))
            assertEquals(expected.getValue(name), actual, name)
        }
    }

    @Test
    fun unfinishedInputFailsOnceStreamingStops() {
        listOf(AIEToolState.INPUT_STREAMING, AIEToolState.INPUT_AVAILABLE).forEach { state ->
            assertEquals(
                AIEToolPresentation("Failed to run grep", AIETraceStatus.Error),
                aieToolPresentation(tool(state).copy(streaming = false)),
            )
            assertEquals(AIETraceStatus.Running, aieToolPresentation(tool(state)).status)
        }
    }

    @Test
    fun titleOverridesEveryDerivedTitle() {
        AIEToolState.entries.forEach { state ->
            assertEquals("Search", aieToolPresentation(tool(state).copy(title = "Search")).title)
        }
    }

    @Test
    fun approvalTitleFallsBackToTitleThenQuestion() {
        val asking = tool(AIEToolState.APPROVAL_REQUESTED)
        assertEquals("Run grep?", aieToolPresentation(asking).title)
        val both = asking.copy(title = "Search", approval = AIEToolApprovalData("a", "Allow search?"))
        assertEquals("Allow search?", aieToolPresentation(both).title)
    }

    @Test
    fun approvalIdFallsBackToTheCallId() {
        assertEquals("t", aieToolApprovalId(tool(AIEToolState.APPROVAL_REQUESTED)))
        assertEquals("ap-201", aieToolApprovalId(cases.getValue("approval requested")))
    }

    @Test
    fun anApprovalNamesTheToolAboveItsDescription() {
        assertEquals("Tool: grep", aieToolApprovalDescription("grep", null))
        assertEquals("Tool: grep", aieToolApprovalDescription("grep", ""))
        assertEquals("Tool: grep\nSearches src", aieToolApprovalDescription("grep", "Searches src"))
        // A confirmation has no tool to name.
        assertEquals("Why", aieToolApprovalDescription(null, "Why"))
        assertNull(aieToolApprovalDescription(null, null))
    }

    @Test
    fun falsyOutputsAreResultsButNullAndEmptyErrorAreNot() {
        val done = tool(AIEToolState.OUTPUT_AVAILABLE)
        listOf(JsonPrimitive(0), JsonPrimitive(false), JsonPrimitive("")).forEach {
            assertTrue(aieToolHasResult(done.copy(output = it)), it.toString())
        }
        assertFalse(aieToolHasResult(done.copy(output = JsonNull)))
        assertFalse(aieToolHasResult(done.copy(errorText = "")))
        assertTrue(aieToolHasResult(done.copy(errorText = "Boom")))
    }

    @Test
    fun stringsShowAsTextAndEverythingElseAsIndentedJson() {
        val text = aieToolCode(JsonPrimitive("a\nb"))
        assertEquals("a\nb" to "text", text.code to text.language)
        val json = aieToolCode(buildJsonObject { put("lines", 42) })
        assertEquals("{\n  \"lines\": 42\n}" to "json", json.code to json.language)
        assertEquals("json", aieToolCode(JsonPrimitive(7)).language)
    }

    @Test
    fun approvingEmitsOnceWithAHaptic() {
        val events = mutableListOf<AIEEvent>()
        var haptics = 0
        val state = AIEToolApprovalState()
        state.resolve("ap-201", approved = true, events::add) { haptics++ }
        state.resolve("ap-201", approved = true, events::add) { haptics++ }
        state.resolve("ap-201", approved = false, events::add) { haptics++ }

        assertEquals(
            listOf(AIEEvent.of("aiux.approval.resolve", "approvalId" to "ap-201", "decision" to "approved")),
            events,
        )
        assertEquals(1, haptics)
        assertTrue(state.pressed)
    }

    @Test
    fun denyingEmitsRejectedWithoutAHaptic() {
        val events = mutableListOf<AIEEvent>()
        var haptics = 0
        AIEToolApprovalState().resolve("ap-201", approved = false, events::add) { haptics++ }

        assertEquals(
            listOf(AIEEvent.of("aiux.approval.resolve", "approvalId" to "ap-201", "decision" to "rejected")),
            events,
        )
        assertEquals(0, haptics)
    }

    @Test
    fun pressedApprovalStaysPressedAfterRestore() {
        val state = AIEToolApprovalState()
        state.resolve("a", approved = false, {}) {}
        val saved = with(AIEToolApprovalState.Saver) { SaverScope { true }.save(state) }!!
        val restored = AIEToolApprovalState.Saver.restore(saved)!!

        assertTrue(restored.pressed)
        restored.resolve("a", approved = true, { error("emitted twice") }) { error("haptic twice") }
    }
}
