package aiux.elements

import aiux.elements.elements.AIETerminalPresentation
import aiux.elements.elements.aieTerminalClearEvent
import aiux.elements.elements.aieTerminalCopyText
import aiux.elements.elements.aieTerminalTail
import aiux.elements.elements.aieTerminalHasOutput
import aiux.elements.elements.aieTerminalPresentation
import aiux.elements.foundation.AIEEvent
import aiux.elements.model.AIETerminalData
import aiux.elements.model.AIETerminalStatus
import aiux.elements.primitives.AIETraceStatus
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

class AIETerminalTest {

    private val cases = AIEFixtures.load("terminal", AIETerminalData.serializer())

    private data class Expected(val title: String, val status: AIETraceStatus, val open: Boolean)

    private val expected = mapOf(
        "running" to Expected("Running npm run build", AIETraceStatus.Running, open = true),
        "done" to Expected("Ran git status --short", AIETraceStatus.Done, open = true),
        "failed" to Expected("pnpm test exited with code 1", AIETraceStatus.Error, open = true),
        "unicode output" to Expected("Ran command", AIETraceStatus.Done, open = true),
    )

    private fun terminal(status: AIETerminalStatus = AIETerminalStatus.DONE, exitCode: Int? = null) =
        AIETerminalData(command = "x", output = "", status = status, exitCode = exitCode)

    @Test
    fun expectationsCoverEveryFixtureCase() {
        assertEquals(cases.keys, expected.keys)
    }

    @Test
    fun everyFixtureCaseHasItsTitleStatusAndOpenState() {
        cases.forEach { (name, data) ->
            val presentation = aieTerminalPresentation(data)
            val actual = Expected(presentation.title, presentation.status, aieTerminalHasOutput(data))
            assertEquals(expected.getValue(name), actual, name)
        }
    }

    @Test
    fun exitCodeZeroWithErrorStatusFailsWithoutACode() {
        assertEquals(
            AIETerminalPresentation("x failed", AIETraceStatus.Error),
            aieTerminalPresentation(terminal(AIETerminalStatus.ERROR, exitCode = 0)),
        )
    }

    @Test
    fun runningBeatsAnExitCode() {
        assertEquals(
            AIETerminalPresentation("Running x", AIETraceStatus.Running),
            aieTerminalPresentation(terminal(AIETerminalStatus.RUNNING, exitCode = 2)),
        )
    }

    @Test
    fun missingCommandIsNamedCommand() {
        assertEquals("Ran command", aieTerminalPresentation(terminal().copy(command = null)).title)
    }

    @Test
    fun emptyOutputStaysClosedUnlessTheDataSaysOpen() {
        assertFalse(aieTerminalHasOutput(terminal()))
        assertTrue(aieTerminalHasOutput(terminal().copy(output = "0")))
    }

    @Test
    fun copiedOutputDropsColourSequences() {
        assertEquals(
            "M  src/app.ts\n?? notes.txt\n",
            aieTerminalCopyText("\u001B[32mM\u001B[0m  src/app.ts\n\u001B[31m??\u001B[0m notes.txt\n"),
        )
    }

    @Test
    fun clearEmitsTheActionWithNoFields() {
        assertEquals(AIEEvent.of("aiux.terminal.clear"), aieTerminalClearEvent())
    }

    @Test
    fun onlyTheLastLinesAreDrawn() {
        assertEquals("", aieTerminalTail("", 2))
        assertEquals("a\nb\n", aieTerminalTail("a\nb\n", 2))
        assertEquals("b\nc", aieTerminalTail("a\nb\nc", 2))
        assertEquals("b\nc\n", aieTerminalTail("a\nb\nc\n", 2))
        assertEquals("\n", aieTerminalTail("a\n\n", 1))
        val long = (1..2500).joinToString("\n") { "line $it" }
        val drawn = aieTerminalTail(long).split('\n')
        assertEquals(2000, drawn.size)
        assertEquals("line 501" to "line 2500", drawn.first() to drawn.last())
        // Copy still takes everything.
        assertEquals(long, aieTerminalCopyText(long))
    }
}
