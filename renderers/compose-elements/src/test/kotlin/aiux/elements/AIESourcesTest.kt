package aiux.elements

import aiux.elements.elements.aieSourceHost
import aiux.elements.elements.aieSourceOpenEvent
import aiux.elements.elements.aieSourceTitle
import aiux.elements.elements.aieSourcesTitle
import aiux.elements.elements.aieSourcesUnique
import aiux.elements.foundation.AIEEvent
import aiux.elements.model.AIESourceData
import aiux.elements.model.AIESourcesData
import kotlin.test.Test
import kotlin.test.assertEquals

class AIESourcesTest {

    private val cases = AIEFixtures.load("sources", AIESourcesData.serializer())

    /** Title (null when nothing renders) and the row titles, in order. */
    private data class Expected(val title: String?, val rows: List<String>)

    private val expected = mapOf(
        "several sources" to Expected(
            "Used 3 sources",
            listOf("Caching guide", "Cache invalidation in practice", "wiki.example-corp.net"),
        ),
        "single open" to Expected("Used 1 source", listOf("Webhook retry policy")),
        "duplicate urls" to Expected("Used 2 sources", listOf("Caching guide", "Guide du cache 缓存指南")),
        "empty" to Expected(null, emptyList()),
    )

    private fun rendered(data: AIESourcesData): Expected {
        val sources = aieSourcesUnique(data.sources)
        if (sources.isEmpty()) return Expected(null, emptyList())
        return Expected(aieSourcesTitle(sources.size), sources.map(::aieSourceTitle))
    }

    @Test
    fun expectationsCoverEveryFixtureCase() {
        assertEquals(cases.keys, expected.keys)
    }

    @Test
    fun everyFixtureCaseHasItsTitleAndRows() {
        cases.forEach { (name, data) ->
            assertEquals(expected.getValue(name), rendered(data), name)
        }
    }

    @Test
    fun firstSourceWinsForEachUrl() {
        val unique = aieSourcesUnique(cases.getValue("duplicate urls").sources)
        assertEquals(listOf("s1", "s3"), unique.map { it.id })
    }

    @Test
    fun emptyTitleFallsBackToHost() {
        assertEquals(
            "docs.example-runtime.dev",
            aieSourceTitle(AIESourceData(id = "s", url = "https://docs.example-runtime.dev/a", title = "")),
        )
    }

    @Test
    fun hostIsTheWholeUrlWhenThereIsNoHost() {
        assertEquals("mailto:a@example.com", aieSourceHost("mailto:a@example.com"))
        assertEquals("not a url", aieSourceHost("not a url"))
    }

    @Test
    fun pressingARowReportsItsSourceAndUrl() {
        val source = AIESourceData(id = "s2", url = "https://blog.example-eng.io/x", title = "Post")
        assertEquals(
            AIEEvent.of("aiux.citation.open", "sourceId" to "s2", "url" to "https://blog.example-eng.io/x"),
            aieSourceOpenEvent(source),
        )
    }
}
