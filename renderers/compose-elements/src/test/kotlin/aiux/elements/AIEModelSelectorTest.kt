package aiux.elements

import aiux.elements.elements.aieEffortSelectEvent
import aiux.elements.elements.aieModelSelectEvent
import aiux.elements.elements.aieModelSelectorPresentation
import aiux.elements.foundation.AIEEvent
import aiux.elements.model.AIEModelOptionData
import aiux.elements.model.AIEModelSelectorData
import aiux.elements.primitives.AIEMenuGroup
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull
import kotlin.test.assertTrue

class AIEModelSelectorTest {

    private val cases = AIEFixtures.load("model-selector", AIEModelSelectorData.serializer())

    /** Titles, then each group as provider to item ids, and the checked ids. */
    private data class Expected(
        val title: String,
        val groups: List<Pair<String?, List<String>>>,
        val effortTitle: String?,
        val efforts: List<String>,
        val checked: List<String>,
    )

    private val expected = mapOf(
        "default" to Expected(
            "Fast",
            listOf("Acme AI" to listOf("fast-1", "deep-1"), "On device" to listOf("local-7b")),
            "Medium",
            listOf("low", "medium", "high"),
            listOf("fast-1", "medium"),
        ),
        "no effort" to Expected(
            "Deep",
            listOf("Acme AI" to listOf("fast-1", "deep-1")),
            null,
            emptyList(),
            listOf("deep-1"),
        ),
        "unicode" to Expected(
            "Modèle compact 小型",
            listOf("Équipe ML" to listOf("compact", "large")),
            "Faible 低",
            listOf("low", "high"),
            listOf("compact", "low"),
        ),
    )

    private fun shape(groups: List<AIEMenuGroup>) = groups.map { group -> group.label to group.items.map { it.id } }

    private fun rendered(data: AIEModelSelectorData): Expected {
        val p = aieModelSelectorPresentation(data)
        return Expected(
            p.title,
            shape(p.groups),
            p.effortTitle,
            p.effortGroups.flatMap { group -> group.items.map { it.id } },
            (p.groups + p.effortGroups).flatMap { it.items }.filter { it.selected == true }.map { it.id },
        )
    }

    @Test
    fun expectationsCoverEveryFixtureCase() {
        assertEquals(cases.keys, expected.keys)
    }

    @Test
    fun everyFixtureCaseHasItsMenus() {
        cases.forEach { (name, data) ->
            assertEquals(expected.getValue(name), rendered(data), name)
        }
    }

    @Test
    fun everyChoiceIsARadioItem() {
        val p = aieModelSelectorPresentation(cases.getValue("default"))
        assertTrue((p.groups + p.effortGroups).flatMap { it.items }.all { it.selected != null })
        assertEquals("Quick replies for small edits", p.groups.first().items.first().description)
    }

    @Test
    fun interleavedProvidersGroupByFirstAppearance() {
        val data = AIEModelSelectorData(
            models = listOf(
                AIEModelOptionData("a", "A", "One"),
                AIEModelOptionData("b", "B"),
                AIEModelOptionData("c", "C", "One"),
                AIEModelOptionData("d", "D", ""),
            ),
            selectedModelId = "missing",
        )
        val p = aieModelSelectorPresentation(data)
        assertEquals("Select model", p.title)
        assertEquals(listOf("One" to listOf("a", "c"), null to listOf("b", "d")), shape(p.groups))
        assertNull(p.effortTitle)
    }

    @Test
    fun anUnknownEffortAsksForOne() {
        val data = cases.getValue("default").copy(selectedEffortId = null)
        assertEquals("Select effort", aieModelSelectorPresentation(data).effortTitle)
    }

    @Test
    fun choosingReportsTheId() {
        assertEquals(AIEEvent.of("aiux.model.select", "modelId" to "deep-1"), aieModelSelectEvent("deep-1"))
        assertEquals(AIEEvent.of("aiux.effort.select", "effortId" to "high"), aieEffortSelectEvent("high"))
    }
}
