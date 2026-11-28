package aiux.elements

import aiux.elements.elements.aieSuggestionSelectEvent
import aiux.elements.foundation.AIEEvent
import aiux.elements.model.AIESuggestionData
import aiux.elements.model.AIESuggestionItemData
import kotlin.test.Test
import kotlin.test.assertEquals

class AIESuggestionTest {

    private val cases = AIEFixtures.load("suggestion", AIESuggestionData.serializer())

    private val expectedCounts = mapOf("default" to 4, "labels only" to 3, "none" to 0)

    @Test
    fun expectationsCoverEveryFixtureCase() {
        assertEquals(cases.keys, expectedCounts.keys)
    }

    @Test
    fun everyItemEmitsItsSelectionWithPromptOrLabel() {
        cases.forEach { (name, data) ->
            assertEquals(expectedCounts.getValue(name), data.suggestions.size, name)
            data.suggestions.forEach { item ->
                assertEquals(
                    AIEEvent.of(
                        "aiux.suggestion.select",
                        "suggestionId" to item.id,
                        "prompt" to (item.prompt ?: item.label),
                    ),
                    aieSuggestionSelectEvent(item),
                    name,
                )
            }
        }
    }

    @Test
    fun aLabelOnlySuggestionSendsItsLabelAsThePrompt() {
        val event = aieSuggestionSelectEvent(AIESuggestionItemData(id = "sg9", label = "Résumer la PR 42"))
        assertEquals(
            AIEEvent.of("aiux.suggestion.select", "suggestionId" to "sg9", "prompt" to "Résumer la PR 42"),
            event,
        )
    }

    @Test
    fun anExplicitPromptIsSentInsteadOfTheLabel() {
        val event = aieSuggestionSelectEvent(AIESuggestionItemData(id = "sg1", label = "Write a test", prompt = "Write unit tests for the parser module."))
        assertEquals(
            AIEEvent.of(
                "aiux.suggestion.select",
                "suggestionId" to "sg1",
                "prompt" to "Write unit tests for the parser module.",
            ),
            event,
        )
    }
}
