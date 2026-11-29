package aiux.elements

import aiux.elements.elements.AIEMessageCopyState
import aiux.elements.elements.AIEMessagePresentation
import aiux.elements.elements.aieMessageActionEvent
import aiux.elements.elements.aieMessageAttachmentOpenEvent
import aiux.elements.elements.aieMessageCitationText
import aiux.elements.elements.aieMessageErrorRetryEvent
import aiux.elements.elements.aieMessageInitial
import aiux.elements.elements.aieMessageLinkEvent
import aiux.elements.elements.aieMessageMenu
import aiux.elements.elements.aieMessagePerform
import aiux.elements.elements.aieMessagePresentation
import aiux.elements.foundation.AIEEvent
import aiux.elements.model.AIEAlign
import aiux.elements.model.AIEFeedback
import aiux.elements.model.AIEMessageAction
import aiux.elements.model.AIEMessageData
import aiux.elements.primitives.AIEBubbleVariant
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

class AIEMessageTest {

    private val cases = AIEFixtures.load("message", AIEMessageData.serializer())

    private fun assistant(actions: List<AIEMessageAction>, bubble: Boolean = true) =
        AIEMessagePresentation(AIEAlign.START, AIEBubbleVariant.Ghost, actions, bubble)

    private val expected = mapOf(
        "assistant streaming" to assistant(emptyList()),
        "user with attachments" to AIEMessagePresentation(
            AIEAlign.END,
            AIEBubbleVariant.Muted,
            listOf(AIEMessageAction.EDIT, AIEMessageAction.COPY),
            true,
        ),
        "system error" to assistant(listOf(AIEMessageAction.RETRY), bubble = false),
        "assistant done" to assistant(
            listOf(AIEMessageAction.COPY, AIEMessageAction.RETRY, AIEMessageAction.GOOD, AIEMessageAction.BAD),
        ),
    )

    @Test
    fun expectationsCoverEveryFixtureCase() {
        assertEquals(cases.keys, expected.keys)
    }

    @Test
    fun everyFixtureCaseHasItsLayoutAndActions() {
        cases.forEach { (name, data) ->
            assertEquals(expected.getValue(name), aieMessagePresentation(data), name)
        }
    }

    @Test
    fun streamingWithoutTextStillHasABubbleAndRepeatsAreDropped() {
        val data = AIEMessageData(
            id = "m",
            text = "",
            streaming = true,
            actions = listOf(AIEMessageAction.COPY, AIEMessageAction.COPY),
        )
        assertEquals(assistant(listOf(AIEMessageAction.COPY)), aieMessagePresentation(data))
    }

    @Test
    fun theMenuHasTheFooterActionsAndChecksTheFeedback() {
        val data = cases.getValue("assistant done")
        val items = aieMessageMenu(aieMessagePresentation(data).actions, data.feedback).single().items
        assertEquals(listOf("Copy", "Retry response", "Good response", "Bad response"), items.map { it.label })
        assertEquals(listOf(null, null, true, false), items.map { it.selected })
        assertEquals(data.actions, items.map { AIEMessageAction.valueOf(it.id) })
        assertEquals(
            listOf(false, false),
            aieMessageMenu(listOf(AIEMessageAction.GOOD, AIEMessageAction.BAD), null)
                .single().items.map { it.selected },
        )
        assertEquals(
            listOf(true),
            aieMessageMenu(listOf(AIEMessageAction.BAD), AIEFeedback.BAD).single().items.map { it.selected },
        )
    }

    @Test
    fun everyActionReportsItsEvent() {
        fun id(action: String) = AIEEvent.of(action, "messageId" to "m4")
        fun feedback(value: String) =
            AIEEvent.of("aiux.message.feedback", "messageId" to "m4", "value" to value)
        val events = mapOf(
            AIEMessageAction.COPY to id("aiux.message.copy"),
            AIEMessageAction.RETRY to id("aiux.message.retry"),
            AIEMessageAction.EDIT to id("aiux.message.edit"),
            AIEMessageAction.GOOD to feedback("good"),
            AIEMessageAction.BAD to feedback("bad"),
        )
        assertEquals(AIEMessageAction.entries.toSet(), events.keys)
        events.forEach { (action, event) -> assertEquals(event, aieMessageActionEvent(action, "m4")) }
        assertEquals(id("aiux.error.retry"), aieMessageErrorRetryEvent("m4"))
        assertEquals(
            AIEEvent.of("aiux.attachment.open", "attachmentId" to "f1"),
            aieMessageAttachmentOpenEvent("f1"),
        )
        assertEquals(
            AIEEvent.of("aiux.link.open", "url" to "https://example.dev"),
            aieMessageLinkEvent("https://example.dev"),
        )
    }

    @Test
    fun copyWritesTheTextShowsTheCheckAndExpires() {
        val copy = AIEMessageCopyState()
        val written = mutableListOf<String>()
        val events = mutableListOf<AIEEvent>()
        fun perform(action: AIEMessageAction) =
            aieMessagePerform(action, "m4", "Done.", copy, written::add, events::add)

        perform(AIEMessageAction.RETRY)
        assertTrue(written.isEmpty())
        assertFalse(copy.copied)

        perform(AIEMessageAction.COPY)
        perform(AIEMessageAction.COPY)
        assertEquals(listOf("Done.", "Done."), written)
        assertTrue(copy.copied)
        // A new press count restarts the timer.
        assertEquals(2, copy.presses)
        assertEquals(3, events.size)

        copy.expire()
        assertFalse(copy.copied)
    }

    @Test
    fun theAvatarInitialIsOneWholeCharacter() {
        assertEquals("J", aieMessageInitial(" jai"))
        assertEquals("小", aieMessageInitial("小型"))
        assertEquals("𠮷", aieMessageInitial("𠮷田"))
        assertEquals("", aieMessageInitial("  "))
        assertEquals("", aieMessageInitial(null))
    }

    @Test
    fun anUnknownCitationKeepsItsLinkText() {
        val text = "See [one](aiux-cite:s1) and [the guide](aiux-cite:s10)."
        assertEquals("one", aieMessageCitationText(text, "s1"))
        assertEquals("the guide", aieMessageCitationText(text, "s10"))
        assertEquals("s2", aieMessageCitationText(text, "s2"))
    }
}
