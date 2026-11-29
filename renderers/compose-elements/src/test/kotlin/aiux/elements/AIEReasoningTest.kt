package aiux.elements

import aiux.elements.elements.AIEReasoningPresentation
import aiux.elements.elements.aieReasoningAutoOpen
import aiux.elements.elements.aieReasoningHasText
import aiux.elements.elements.aieReasoningLinkEvent
import aiux.elements.elements.aieReasoningPresentation
import aiux.elements.elements.aieReasoningSeconds
import aiux.elements.foundation.AIEEvent
import aiux.elements.model.AIEReasoningData
import aiux.elements.primitives.AIETraceStatus
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

class AIEReasoningTest {

    private val cases = AIEFixtures.load("reasoning", AIEReasoningData.serializer())

    private data class Expected(
        val title: String,
        val status: AIETraceStatus,
        val hasText: Boolean,
        val autoOpen: Boolean,
    )

    private val expected = mapOf(
        "streaming with text" to Expected("Thinking", AIETraceStatus.Running, hasText = true, autoOpen = true),
        "done" to Expected("Thought for 7s", AIETraceStatus.Done, hasText = true, autoOpen = false),
        "short" to Expected("Thought for 1s", AIETraceStatus.Done, hasText = true, autoOpen = false),
        "no text yet" to Expected("Thinking", AIETraceStatus.Running, hasText = false, autoOpen = true),
    )

    @Test
    fun expectationsCoverEveryFixtureCase() {
        assertEquals(cases.keys, expected.keys)
    }

    @Test
    fun everyFixtureCaseHasItsTitleStatusTextAndOpenState() {
        cases.forEach { (name, data) ->
            val presentation = aieReasoningPresentation(data.streaming == true, data.durationMs)
            val actual = Expected(
                presentation.title,
                presentation.status,
                aieReasoningHasText(data),
                aieReasoningAutoOpen(data),
            )
            assertEquals(expected.getValue(name), actual, name)
        }
    }

    @Test
    fun durationRoundsHalfUpAndNeverBelowOneSecond() {
        assertEquals(1L, aieReasoningSeconds(0))
        assertEquals(1L, aieReasoningSeconds(499))
        assertEquals(1L, aieReasoningSeconds(400))
        assertEquals(2L, aieReasoningSeconds(1500))
        assertEquals(2L, aieReasoningSeconds(2499))
        assertEquals(3L, aieReasoningSeconds(2500))
    }

    @Test
    fun withoutDurationTheTitleIsPlainThought() {
        assertEquals(
            AIEReasoningPresentation("Thought", AIETraceStatus.Done),
            aieReasoningPresentation(streaming = false, durationMs = null),
        )
    }

    @Test
    fun blankTextCountsAsNoText() {
        assertFalse(aieReasoningHasText(AIEReasoningData(text = "  \n ")))
        assertTrue(aieReasoningHasText(AIEReasoningData(text = "x")))
    }

    @Test
    fun defaultOpenWinsOverStreaming() {
        assertTrue(aieReasoningAutoOpen(AIEReasoningData(text = "x", streaming = false, defaultOpen = true)))
        assertFalse(aieReasoningAutoOpen(AIEReasoningData(text = "x", streaming = true, defaultOpen = false)))
    }

    @Test
    fun linkTapsReportTheUrl() {
        assertEquals(
            AIEEvent.of("aiux.link.open", "url" to "https://example.com"),
            aieReasoningLinkEvent("https://example.com"),
        )
    }
}
