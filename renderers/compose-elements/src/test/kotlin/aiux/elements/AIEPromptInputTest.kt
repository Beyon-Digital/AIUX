package aiux.elements

import aiux.elements.elements.AIEPromptDraftState
import aiux.elements.elements.AIEPromptInputPresentation
import aiux.elements.elements.AIEPromptInputSubmitState
import aiux.elements.elements.aiePromptInputAttachEvent
import aiux.elements.elements.aiePromptInputCanSend
import aiux.elements.elements.aiePromptInputCancelEvent
import aiux.elements.elements.aiePromptInputPresentation
import aiux.elements.elements.aiePromptInputRemoveEvent
import aiux.elements.foundation.AIEEvent
import aiux.elements.model.AIEChatStatus
import aiux.elements.model.AIEPromptInputData
import androidx.compose.runtime.saveable.SaverScope
import androidx.compose.ui.text.TextRange
import androidx.compose.ui.text.input.TextFieldValue
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

class AIEPromptInputTest {

    private val cases = AIEFixtures.load("prompt-input", AIEPromptInputData.serializer())

    private data class Expected(val presentation: AIEPromptInputPresentation, val canSend: Boolean)

    private fun expect(
        submit: AIEPromptInputSubmitState,
        canSend: Boolean,
        placeholder: String = "Send a message",
    ) = Expected(AIEPromptInputPresentation(placeholder, submit), canSend)

    private val expected = mapOf(
        "empty" to expect(AIEPromptInputSubmitState.Send, false),
        "draft with attachment" to expect(AIEPromptInputSubmitState.Send, true),
        "submitted" to expect(AIEPromptInputSubmitState.Sending, false),
        "streaming" to expect(AIEPromptInputSubmitState.Stop, false),
        "disabled" to expect(AIEPromptInputSubmitState.Send, false, "Sign in to send messages"),
    )

    private val events = mutableListOf<AIEEvent>()
    private var haptics = 0

    private fun AIEPromptDraftState.press(data: AIEPromptInputData) = send(data, events::add) { haptics++ }

    @Test
    fun expectationsCoverEveryFixtureCase() {
        assertEquals(cases.keys, expected.keys)
    }

    @Test
    fun everyFixtureCaseHasItsButtonAndPlaceholder() {
        cases.forEach { (name, data) ->
            val actual = Expected(
                aiePromptInputPresentation(data),
                aiePromptInputCanSend(data, data.value.orEmpty()),
            )
            assertEquals(expected.getValue(name), actual, name)
        }
    }

    @Test
    fun anErrorOrMissingStatusCanSend() {
        listOf(AIEChatStatus.ERROR, null).forEach {
            assertTrue(aiePromptInputCanSend(AIEPromptInputData(status = it), "hi"))
        }
    }

    @Test
    fun blankTextNeedsAnAttachment() {
        assertFalse(aiePromptInputCanSend(AIEPromptInputData(), " \n "))
        val attached = cases.getValue("draft with attachment")
        assertTrue(aiePromptInputCanSend(attached, ""))
        assertFalse(aiePromptInputCanSend(attached.copy(disabled = true), "hi"))
    }

    @Test
    fun sendTrimsTheDraftReportsItAndClears() {
        val data = cases.getValue("draft with attachment")
            .copy(modelSelector = cases.getValue("empty").modelSelector)
        val state = AIEPromptDraftState("  Fix it\nplease  ")
        state.press(data)
        assertEquals(
            listOf(
                AIEEvent.of(
                    "aiux.composer.send",
                    "text" to "Fix it\nplease",
                    "attachmentIds" to listOf("a1"),
                    "modelId" to "fast-1",
                ),
            ),
            events,
        )
        assertEquals("", state.value.text)
        assertEquals(1, haptics)
    }

    @Test
    fun theSelectedEffortIsSentAndAbsentChoicesAreOmitted() {
        val selector = cases.getValue("empty").modelSelector!!.copy(selectedEffortId = "high")
        AIEPromptDraftState("a").press(AIEPromptInputData(modelSelector = selector))
        AIEPromptDraftState("b").press(AIEPromptInputData())
        assertEquals(
            listOf(
                AIEEvent.of(
                    "aiux.composer.send",
                    "text" to "a",
                    "attachmentIds" to emptyList<String>(),
                    "modelId" to "fast-1",
                    "effortId" to "high",
                ),
                AIEEvent.of("aiux.composer.send", "text" to "b", "attachmentIds" to emptyList<String>()),
            ),
            events,
        )
    }

    @Test
    fun aSecondPressSendsNothing() {
        val state = AIEPromptDraftState("once")
        state.press(AIEPromptInputData())
        state.press(AIEPromptInputData())
        assertEquals(1, events.size)
        assertEquals(1, haptics)
    }

    @Test
    fun aRefusedSendKeepsTheDraft() {
        val state = AIEPromptDraftState("wait")
        state.press(AIEPromptInputData(status = AIEChatStatus.STREAMING))
        assertEquals("wait", state.value.text)
        assertTrue(events.isEmpty())
        assertEquals(0, haptics)
    }

    @Test
    fun onlyTextEditsAreReported() {
        val state = AIEPromptDraftState(null)
        state.change(TextFieldValue("ab", TextRange(2)), events::add)
        state.change(TextFieldValue("ab", TextRange(0)), events::add)
        assertEquals(listOf(AIEEvent.of("aiux.composer.change", "text" to "ab")), events)
        assertEquals(TextRange(0), state.value.selection)
    }

    @Test
    fun onlyANewHostValueReplacesTheDraft() {
        val state = AIEPromptDraftState("")
        state.change(TextFieldValue("typed", TextRange(1)), events::add)
        state.sync("")
        assertEquals("typed", state.value.text)
        state.sync(null)
        assertEquals("typed", state.value.text)
        state.sync("typed")
        assertEquals(TextRange(1), state.value.selection)
        state.sync("from host")
        assertEquals(TextFieldValue("from host", TextRange(9)), state.value)
    }

    @Test
    fun aClearedDraftStaysClearedUntilTheHostChanges() {
        val state = AIEPromptDraftState("hello")
        state.press(AIEPromptInputData(value = "hello"))
        state.sync("hello")
        assertEquals("", state.value.text)
    }

    @Test
    fun theDraftSurvivesSaveAndRestore() {
        listOf("host", null).forEach { host ->
            val state = AIEPromptDraftState(host)
            state.change(TextFieldValue("edited", TextRange(2, 4)), events::add)
            val saved = with(AIEPromptDraftState.Saver) { SaverScope { true }.save(state) }!!
            val restored = AIEPromptDraftState.Saver.restore(saved)!!
            assertEquals(state.value, restored.value)
            restored.sync(host)
            assertEquals("edited", restored.value.text)
        }
    }

    @Test
    fun theOtherControlsReportTheirActions() {
        assertEquals(AIEEvent.of("aiux.composer.cancel"), aiePromptInputCancelEvent())
        assertEquals(AIEEvent.of("aiux.composer.attach"), aiePromptInputAttachEvent())
        assertEquals(
            AIEEvent.of("aiux.composer.attachment.remove", "attachmentId" to "a1"),
            aiePromptInputRemoveEvent("a1"),
        )
    }
}
