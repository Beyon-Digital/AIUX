package aiux.elements

import aiux.elements.elements.aieCompactCount
import aiux.elements.elements.aieContextPresentation
import aiux.elements.elements.aieCostLabel
import aiux.elements.model.AIEContextData
import kotlin.test.Test
import kotlin.test.assertEquals

class AIEContextTest {

    private val cases = AIEFixtures.load("context", AIEContextData.serializer())

    private data class Expected(
        val title: String,
        val percent: Int,
        val used: String,
        val max: String,
        val rows: List<Pair<String, String>>,
    )

    private val expected = mapOf(
        "default" to Expected(
            title = "6% context",
            percent = 6,
            used = "12.3K",
            max = "200K",
            rows = listOf(
                "Input" to "9.8K",
                "Output" to "2.1K",
                "Reasoning" to "400",
                "Cached" to "6.5K",
                "Cost" to "\$0.0421",
            ),
        ),
        "near limit" to Expected(
            title = "92% context",
            percent = 92,
            used = "183.5K",
            max = "200K",
            rows = listOf("Input" to "170.2K", "Output" to "13.3K"),
        ),
        "empty" to Expected(
            title = "0% context",
            percent = 0,
            used = "0",
            max = "200K",
            rows = emptyList(),
        ),
        "no cost" to Expected(
            title = "13% context",
            percent = 13,
            used = "4.1K",
            max = "32K",
            rows = listOf("Input" to "3.9K", "Output" to "196"),
        ),
    )

    @Test
    fun expectationsCoverEveryFixtureCase() {
        assertEquals(cases.keys, expected.keys)
    }

    @Test
    fun everyCaseHasItsTitlePercentageCountsAndRows() {
        cases.forEach { (name, data) ->
            val presentation = aieContextPresentation(data)
            val want = expected.getValue(name)
            val actual = Expected(
                title = presentation.title,
                percent = presentation.percent,
                used = presentation.used,
                max = presentation.max,
                rows = presentation.rows.map { it.label to it.value },
            )
            assertEquals(want, actual, name)
        }
    }

    @Test
    fun percentageIsClampedAndSafeWithoutACapacity() {
        val over = AIEContextData(usedTokens = 300, maxTokens = 200)
        assertEquals(100, aieContextPresentation(over).percent)
        val noMax = AIEContextData(usedTokens = 5, maxTokens = 0)
        assertEquals(0, aieContextPresentation(noMax).percent)
    }

    @Test
    fun zeroCountsAreShownAndAbsentCountsAreNot() {
        val data = AIEContextData(usedTokens = 0, maxTokens = 10, inputTokens = 0, cachedTokens = 0)
        assertEquals(
            listOf("Input" to "0", "Cached" to "0"),
            aieContextPresentation(data).rows.map { it.label to it.value },
        )
    }

    @Test
    fun compactCountsRoundLikeEnUsCompactFormat() {
        val table = mapOf(
            0L to "0",
            999L to "999",
            1_000L to "1K",
            1_050L to "1.1K",
            12_300L to "12.3K",
            999_949L to "999.9K",
            999_950L to "1M",
            1_049_000L to "1M",
            2_500_000_000L to "2.5B",
        )
        table.forEach { (value, text) -> assertEquals(text, aieCompactCount(value), value.toString()) }
    }

    @Test
    fun costKeepsBetweenTwoAndFourFractionDigits() {
        assertEquals("\$0.0421", aieCostLabel(0.0421))
        assertEquals("\$0.50", aieCostLabel(0.5))
        assertEquals("\$1.2346", aieCostLabel(1.23456))
        assertEquals("\$0.00", aieCostLabel(0.0))
        assertEquals("-\$0.01", aieCostLabel(-0.01))
    }
}
