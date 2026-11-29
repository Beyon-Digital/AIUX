package aiux.elements

import aiux.elements.elements.aieTaskItemIcon
import aiux.elements.elements.aieTaskPresentation
import aiux.elements.icons.AIEIconName
import aiux.elements.model.AIETaskData
import aiux.elements.model.AIETaskItemIcon
import aiux.elements.primitives.AIETraceStatus
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

class AIETaskTest {

    private val cases = AIEFixtures.load("task", AIETaskData.serializer())

    private data class Expected(val title: String, val status: AIETraceStatus, val autoOpen: Boolean)

    private val expected = mapOf(
        "running" to Expected("Investigating flaky checkout tests", AIETraceStatus.Running, true),
        "complete" to Expected("Updated the lint config", AIETraceStatus.Done, false),
        "error" to Expected("Migrating the settings page", AIETraceStatus.Error, true),
        "unicode" to Expected("Mise à jour des traductions 翻译更新", AIETraceStatus.Pending, true),
    )

    @Test
    fun expectationsCoverEveryFixtureCase() {
        assertEquals(cases.keys, expected.keys)
    }

    @Test
    fun everyFixtureCaseHasItsTitleStatusAndOpenState() {
        cases.forEach { (name, data) ->
            val presentation = aieTaskPresentation(data)
            val actual = Expected(presentation.title, presentation.status, presentation.autoOpen)
            assertEquals(expected.getValue(name), actual, name)
        }
    }

    @Test
    fun defaultOpenOverridesTheStatusRule() {
        val complete = cases.getValue("complete")
        assertEquals(true, aieTaskPresentation(complete.copy(defaultOpen = true)).autoOpen)
        assertEquals(false, aieTaskPresentation(cases.getValue("running").copy(defaultOpen = false)).autoOpen)
    }

    @Test
    fun itemIconsMapAndNoneDrawsNothing() {
        assertEquals(AIEIconName.Search, aieTaskItemIcon(AIETaskItemIcon.SEARCH))
        assertEquals(AIEIconName.FileText, aieTaskItemIcon(AIETaskItemIcon.FILE))
        assertNull(aieTaskItemIcon(AIETaskItemIcon.NONE))
        assertNull(aieTaskItemIcon(null))
    }
}
