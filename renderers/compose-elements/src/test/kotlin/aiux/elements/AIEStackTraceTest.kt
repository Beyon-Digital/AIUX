package aiux.elements

import aiux.elements.elements.AIEStackTracePresentation
import aiux.elements.elements.aieFormatStackTrace
import aiux.elements.elements.aieStackFrameEvent
import aiux.elements.elements.aieStackFrameLocation
import aiux.elements.elements.aieStackTraceCopyText
import aiux.elements.elements.aieStackTracePresentation
import aiux.elements.foundation.AIEEvent
import aiux.elements.model.AIEStackFrameData
import aiux.elements.model.AIEStackTraceData
import aiux.elements.primitives.AIETraceStatus
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

class AIEStackTraceTest {

    private val cases = AIEFixtures.load("stack-trace", AIEStackTraceData.serializer())

    private data class Expected(val title: String, val open: Boolean)

    private val expected = mapOf(
        "node error" to Expected("Failed: TypeError: Cannot read properties of undefined (reading 'id')", open = false),
        "timeout without frames" to Expected("Failed: Request timed out after 30 seconds", open = false),
        "unicode message" to Expected("Failed: KeyError: Clé introuvable : données utilisateur 找不到键", open = true),
    )

    @Test
    fun expectationsCoverEveryFixtureCase() {
        assertEquals(cases.keys, expected.keys)
    }

    @Test
    fun everyFixtureCaseHasItsTitleAlwaysErrorAndDefaultOpen() {
        cases.forEach { (name, data) ->
            val presentation = aieStackTracePresentation(data)
            assertEquals(AIETraceStatus.Error, presentation.status, name)
            val open = data.defaultOpen ?: false
            assertEquals(expected.getValue(name), Expected(presentation.title, open), name)
        }
    }

    @Test
    fun copyUsesTheRawTextWhenThereIsSome() {
        val node = cases.getValue("node error")
        assertEquals(node.raw, aieStackTraceCopyText(node))
    }

    @Test
    fun copyFormatsFramesWhenThereIsNoRawText() {
        assertEquals(
            "KeyError: Clé introuvable : données utilisateur 找不到键\n" +
                "    at lire_profil (app/profils.py:17)\n" +
                "    at wsgi_app (venv/lib/site-packages/flask/app.py:1511)",
            aieStackTraceCopyText(cases.getValue("unicode message")),
        )
    }

    @Test
    fun copyOfAnErrorWithoutFramesIsItsMessage() {
        assertEquals(
            "Request timed out after 30 seconds",
            aieFormatStackTrace(cases.getValue("timeout without frames")),
        )
    }

    @Test
    fun locationLeavesOutMissingLineAndColumnAndNeedsAFile() {
        assertEquals(
            "node:internal/process/task_queues:95",
            aieStackFrameLocation(AIEStackFrameData(file = "node:internal/process/task_queues", line = 95)),
        )
        assertEquals("a.ts:3", aieStackFrameLocation(AIEStackFrameData(file = "a.ts", line = 3)))
        assertNull(aieStackFrameLocation(AIEStackFrameData(functionName = "f", line = 3)))
    }

    @Test
    fun anonymousFramesFormatWithoutAFunctionName() {
        val data = AIEStackTraceData(message = "boom", frames = listOf(AIEStackFrameData(line = 2)))
        assertEquals("boom\n    at <anonymous>", aieFormatStackTrace(data))
    }

    @Test
    fun openingAFrameEmitsItsLocation() {
        val frame = cases.getValue("unicode message").frames.first()
        assertEquals(
            AIEEvent.of("aiux.stacktrace.openFrame", "file" to "app/profils.py", "line" to 17),
            aieStackFrameEvent(frame),
        )
    }

    @Test
    fun presentationIsErrorWithTheSummaryTitle() {
        assertEquals(
            AIEStackTracePresentation("Failed: boom"),
            aieStackTracePresentation(AIEStackTraceData(message = "boom")),
        )
    }
}
