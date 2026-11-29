package aiux.elements

import aiux.elements.elements.AIEInlineCitationPresentation
import aiux.elements.elements.aieInlineCitationPresentation
import aiux.elements.model.AIEInlineCitationData
import aiux.elements.model.AIESourceData
import kotlin.test.Test
import kotlin.test.assertEquals

class AIEInlineCitationTest {

    private val cases = AIEFixtures.load("inline-citation", AIEInlineCitationData.serializer())

    private val expected = mapOf(
        "single source" to AIEInlineCitationPresentation(
            "docs.example-runtime.dev",
            "Source: docs.example-runtime.dev",
        ),
        "several sources" to AIEInlineCitationPresentation(
            "aws.example-cloud.dev +2",
            "Sources: aws.example-cloud.dev and 2 more",
        ),
        "no sentence" to AIEInlineCitationPresentation(
            "github.example-org.dev",
            "Source: github.example-org.dev",
        ),
        "no sources" to AIEInlineCitationPresentation(),
    )

    @Test
    fun expectationsCoverEveryFixtureCase() {
        assertEquals(cases.keys, expected.keys)
    }

    @Test
    fun everyFixtureCaseHasItsLabel() {
        cases.forEach { (name, data) ->
            assertEquals(expected.getValue(name), aieInlineCitationPresentation(data), name)
        }
    }

    @Test
    fun aSourceWithoutAUrlIsNamedByItsTitle() {
        fun label(vararg sources: AIESourceData) =
            aieInlineCitationPresentation(AIEInlineCitationData(sources = sources.toList())).label
        val titled = AIESourceData("s", "", title = "Pagination notes")
        assertEquals("Pagination notes", label(titled))
        assertEquals("Pagination notes +1", label(titled, titled))
        assertEquals("Source", label(AIESourceData("s", "")))
    }

    @Test
    fun aUrlWithoutAHostIsShownWhole() {
        val data = AIEInlineCitationData(sources = listOf(AIESourceData("s", "mailto:a@example.com")))
        assertEquals("mailto:a@example.com", aieInlineCitationPresentation(data).label)
    }
}
