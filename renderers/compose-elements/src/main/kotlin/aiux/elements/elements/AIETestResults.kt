package aiux.elements.elements

import aiux.elements.code.AIECodeBlock
import aiux.elements.code.AIECodeBlockSize
import aiux.elements.foundation.AIEEventHandler
import aiux.elements.icons.AIEIcon
import aiux.elements.icons.AIEIconName
import aiux.elements.model.AIETestCaseData
import aiux.elements.model.AIETestResultsData
import aiux.elements.model.AIETestStatus
import aiux.elements.primitives.AIESpinner
import aiux.elements.primitives.AIETraceCollapsible
import aiux.elements.primitives.AIETraceLine
import aiux.elements.primitives.AIETraceStatus
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp

// Presentation: pure, no Compose.

data class AIETestResultsPresentation(
    val title: String,
    /** Error when any test failed, running while a test runs, otherwise plain. */
    val status: AIETraceStatus = AIETraceStatus.Done,
)

/** "Ran N tests, M failed", with ", K skipped" when any test is skipped. */
fun aieTestResultsPresentation(data: AIETestResultsData): AIETestResultsPresentation {
    val tests = data.suites.flatMap { it.tests }
    val failed = tests.count { it.status == AIETestStatus.FAILED }
    val skipped = tests.count { it.status == AIETestStatus.SKIPPED }
    val running = tests.any { it.status == AIETestStatus.RUNNING }

    val title = buildString {
        append("Ran ${tests.size} tests, $failed failed")
        if (skipped > 0) append(", $skipped skipped")
    }
    val status = when {
        failed > 0 -> AIETraceStatus.Error
        running -> AIETraceStatus.Running
        else -> AIETraceStatus.Done
    }
    return AIETestResultsPresentation(title, status)
}

/** Passed is plain, failed is destructive, skipped is dimmed, running shimmers. */
internal fun aieTestTraceStatus(status: AIETestStatus): AIETraceStatus = when (status) {
    AIETestStatus.PASSED -> AIETraceStatus.Done
    AIETestStatus.FAILED -> AIETraceStatus.Error
    AIETestStatus.SKIPPED -> AIETraceStatus.Pending
    AIETestStatus.RUNNING -> AIETraceStatus.Running
}

/** Suite titles name the file, its test count and its failures. */
internal fun aieTestSuiteTitle(name: String, tests: List<AIETestCaseData>): String {
    val failed = tests.count { it.status == AIETestStatus.FAILED }
    return "$name, ${tests.size} tests, $failed failed"
}

/** The block a failed test expands to: its stack, or else its message. Null when nothing to show. */
internal fun aieTestErrorText(test: AIETestCaseData): String? =
    if (test.status == AIETestStatus.FAILED) test.errorStack ?: test.errorMessage else null

/** "842 ms" below a second, then "48s" or "1m 5s". */
internal fun aieTestDurationLabel(ms: Long): String =
    if (ms < 1000) "$ms ms" else aieDurationLabel(ms)

/** Whole seconds, rounding halves up as the web renderer does, then minutes and seconds. */
internal fun aieDurationLabel(ms: Long): String {
    val total = (ms.coerceAtLeast(0) + 500) / 1000
    val minutes = total / 60
    val seconds = total % 60
    return if (minutes > 0) "${minutes}m ${seconds}s" else "${seconds}s"
}

// Slot components.

// SPEC: code blocks scroll beyond 256.
private val TestErrorMaxHeight = 256.dp

@Composable
private fun AIETestResultsStatusIcon(status: AIETraceStatus) {
    when (status) {
        AIETraceStatus.Running -> AIESpinner()
        AIETraceStatus.Error -> AIEIcon(AIEIconName.CircleX)
        else -> AIEIcon(AIEIconName.CircleCheck)
    }
}

@Composable
private fun AIETestCaseIcon(status: AIETestStatus) {
    when (status) {
        AIETestStatus.PASSED -> AIEIcon(AIEIconName.Check)
        AIETestStatus.FAILED -> AIEIcon(AIEIconName.X)
        AIETestStatus.SKIPPED -> AIEIcon(AIEIconName.CircleDashed)
        AIETestStatus.RUNNING -> AIESpinner()
    }
}

/**
 * A test run summary, closed by default. Suites go in [content].
 * ```
 * AIETestResults("Ran 4 tests, 2 failed", AIETraceStatus.Error, durationMs = 8421) { AIETestSuite(...) }
 * ```
 */
@Composable
fun AIETestResults(
    title: String,
    status: AIETraceStatus = AIETraceStatus.Done,
    modifier: Modifier = Modifier,
    durationMs: Long? = null,
    defaultOpen: Boolean? = null,
    content: @Composable ColumnScope.() -> Unit,
) {
    AIETraceCollapsible(
        title = title,
        icon = { AIETestResultsStatusIcon(status) },
        status = status,
        description = durationMs?.let { aieTestDurationLabel(it) },
        defaultOpen = defaultOpen,
        modifier = modifier,
        content = content,
    )
}

/** One file of tests. Open when any test in it failed. */
@Composable
fun AIETestSuite(name: String, tests: List<AIETestCaseData>, modifier: Modifier = Modifier) {
    val failed = tests.count { it.status == AIETestStatus.FAILED }
    AIETraceCollapsible(
        title = aieTestSuiteTitle(name, tests),
        status = if (failed > 0) AIETraceStatus.Error else AIETraceStatus.Done,
        automaticOpen = failed > 0,
        modifier = modifier,
    ) {
        tests.forEach { test -> AIETestCase(test) }
    }
}

/** One test. A failed test with an error expands to a destructive block. */
@Composable
fun AIETestCase(test: AIETestCaseData, modifier: Modifier = Modifier) {
    val status = aieTestTraceStatus(test.status)
    val description = test.durationMs?.let { aieTestDurationLabel(it) }
    val error = aieTestErrorText(test)
    if (error == null) {
        AIETraceLine(
            title = test.name,
            icon = { AIETestCaseIcon(test.status) },
            status = status,
            description = description,
            modifier = modifier,
        )
    } else {
        AIETraceCollapsible(
            title = test.name,
            icon = { AIETestCaseIcon(test.status) },
            status = status,
            description = description,
            modifier = modifier,
        ) {
            AIECodeBlock(
                code = error,
                size = AIECodeBlockSize.Sm,
                destructive = true,
                wrap = true,
                maxHeight = TestErrorMaxHeight,
                showCopy = false,
            )
        }
    }
}

// Data view.

/** A test run drawn from data. Without suites it is a plain line. No events are emitted. */
@Composable
fun AIETestResultsView(
    data: AIETestResultsData,
    onEvent: AIEEventHandler = {},
    modifier: Modifier = Modifier,
) {
    val presentation = aieTestResultsPresentation(data)
    if (data.suites.isEmpty()) {
        AIETraceLine(
            title = presentation.title,
            icon = { AIETestResultsStatusIcon(presentation.status) },
            status = presentation.status,
            modifier = modifier,
        )
    } else {
        AIETestResults(
            title = presentation.title,
            status = presentation.status,
            modifier = modifier,
            durationMs = data.durationMs,
            defaultOpen = data.defaultOpen,
        ) {
            data.suites.forEach { suite -> AIETestSuite(suite.name, suite.tests) }
        }
    }
}
