package aiux.elements

import aiux.elements.elements.aieFormatDuration
import aiux.elements.elements.aieSubagentPresentation
import aiux.elements.model.AIESubagentData
import aiux.elements.model.AIEStepStatus
import aiux.elements.primitives.AIETraceStatus
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

class AIESubagentTest {

    private val cases = AIEFixtures.load("subagent", AIESubagentData.serializer())

    private data class Expected(val title: String, val status: AIETraceStatus, val description: String?)

    private val expected = mapOf(
        "running" to Expected("Running the researcher agent", AIETraceStatus.Running, null),
        "complete" to Expected("Ran the reviewer agent", AIETraceStatus.Done, "1m 5s"),
        "failed" to Expected("Failed to run the migrator agent", AIETraceStatus.Error, "5s"),
    )

    @Test
    fun expectationsCoverEveryFixtureCase() {
        assertEquals(cases.keys, expected.keys)
    }

    @Test
    fun everyFixtureCaseHasItsTitleStatusAndDuration() {
        cases.forEach { (name, data) ->
            val presentation = aieSubagentPresentation(data)
            val actual = Expected(presentation.title, presentation.status, presentation.description)
            assertEquals(expected.getValue(name), actual, name)
        }
    }

    @Test
    fun pendingReadsAsRunningWithPendingStatus() {
        val pending = cases.getValue("running").copy(status = AIEStepStatus.PENDING, durationMs = null)
        val presentation = aieSubagentPresentation(pending)
        assertEquals("Running the researcher agent", presentation.title)
        assertEquals(AIETraceStatus.Pending, presentation.status)
    }

    @Test
    fun durationsRoundToWholeSecondsAndShowMinutes() {
        assertEquals("0s", aieFormatDuration(0))
        assertEquals("0s", aieFormatDuration(-1_000))
        assertEquals("59s", aieFormatDuration(59_499))
        assertEquals("1m 0s", aieFormatDuration(59_500))
        assertEquals("1m 5s", aieFormatDuration(65_000))
        assertEquals("5s", aieFormatDuration(4_800))
    }

    @Test
    fun onlyRunsWithOutputHaveAnOutputBlock() {
        assertTrue(cases.getValue("running").output.isNullOrEmpty())
        assertFalse(cases.getValue("complete").output.isNullOrEmpty())
    }
}
