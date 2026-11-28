package aiux.elements

import aiux.elements.elements.AIETestResultsPresentation
import aiux.elements.elements.aieDurationLabel
import aiux.elements.elements.aieTestDurationLabel
import aiux.elements.elements.aieTestErrorText
import aiux.elements.elements.aieTestResultsPresentation
import aiux.elements.elements.aieTestSuiteTitle
import aiux.elements.elements.aieTestTraceStatus
import aiux.elements.model.AIETestCaseData
import aiux.elements.model.AIETestResultsData
import aiux.elements.model.AIETestStatus
import aiux.elements.primitives.AIETraceStatus
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

class AIETestResultsTest {

    private val cases = AIEFixtures.load("test-results", AIETestResultsData.serializer())

    private val expected = mapOf(
        "failed" to AIETestResultsPresentation("Ran 4 tests, 2 failed", AIETraceStatus.Error),
        "passed with skipped" to AIETestResultsPresentation("Ran 3 tests, 0 failed, 1 skipped", AIETraceStatus.Done),
        "running" to AIETestResultsPresentation("Ran 3 tests, 0 failed", AIETraceStatus.Running),
        "empty" to AIETestResultsPresentation("Ran 0 tests, 0 failed", AIETraceStatus.Done),
    )

    @Test
    fun expectationsCoverEveryFixtureCase() {
        assertEquals(cases.keys, expected.keys)
    }

    @Test
    fun everyFixtureCaseHasItsTitleAndStatus() {
        cases.forEach { (name, data) ->
            assertEquals(expected.getValue(name), aieTestResultsPresentation(data), name)
        }
    }

    @Test
    fun failureBeatsRunning() {
        val both = AIETestResultsData(
            suites = listOf(
                cases.getValue("running").suites.single().let { suite ->
                    suite.copy(tests = suite.tests + AIETestCaseData("broken", AIETestStatus.FAILED))
                },
            ),
        )
        assertEquals(AIETraceStatus.Error, aieTestResultsPresentation(both).status)
    }

    @Test
    fun eachTestStatusHasItsTraceStatus() {
        assertEquals(AIETraceStatus.Done, aieTestTraceStatus(AIETestStatus.PASSED))
        assertEquals(AIETraceStatus.Error, aieTestTraceStatus(AIETestStatus.FAILED))
        assertEquals(AIETraceStatus.Pending, aieTestTraceStatus(AIETestStatus.SKIPPED))
        assertEquals(AIETraceStatus.Running, aieTestTraceStatus(AIETestStatus.RUNNING))
    }

    @Test
    fun suiteTitlesNameTheFileAndCountTheirFailures() {
        val failed = cases.getValue("failed").suites
        assertEquals(
            "src/checkout/cart.test.ts, 2 tests, 1 failed",
            aieTestSuiteTitle(failed[0].name, failed[0].tests),
        )
    }

    @Test
    fun aFailedTestExpandsToItsStackThenItsMessage() {
        val tests = cases.getValue("failed").suites.flatMap { it.tests }
        assertEquals("AssertionError: expected 'expired' to equal 'active'\n    at src/checkout/cart.test.ts:57:5",
            aieTestErrorText(tests[1]))
        assertEquals("Received length: 0, expected length: 2", aieTestErrorText(tests[3]))
        assertNull(aieTestErrorText(tests[0]))
    }

    @Test
    fun durationsShowMillisecondsThenSecondsThenMinutes() {
        assertEquals("42 ms", aieTestDurationLabel(42))
        assertEquals("999 ms", aieTestDurationLabel(999))
        assertEquals("1s", aieTestDurationLabel(1000))
        assertEquals("8s", aieDurationLabel(8421))
        assertEquals("48s", aieDurationLabel(48_000))
        assertEquals("1m 5s", aieDurationLabel(65_000))
        assertEquals("1m 0s", aieDurationLabel(59_600))
    }
}
