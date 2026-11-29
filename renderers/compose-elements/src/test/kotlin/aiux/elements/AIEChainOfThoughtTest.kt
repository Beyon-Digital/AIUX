package aiux.elements

import aiux.elements.elements.AIEChainOfThoughtPresentation
import aiux.elements.elements.aieChainOfThoughtAutoOpen
import aiux.elements.elements.aieChainOfThoughtPresentation
import aiux.elements.elements.aieChainOfThoughtStepPresentation
import aiux.elements.icons.AIEIconName
import aiux.elements.model.AIEChainOfThoughtData
import aiux.elements.model.AIEChainOfThoughtStepData
import aiux.elements.model.AIEStepStatus
import aiux.elements.primitives.AIETraceStatus
import kotlin.test.Test
import kotlin.test.assertEquals

class AIEChainOfThoughtTest {

    private val cases = AIEFixtures.load("chain-of-thought", AIEChainOfThoughtData.serializer())

    private data class Expected(val title: String, val status: AIETraceStatus, val autoOpen: Boolean)

    private val expected = mapOf(
        "running" to Expected("Researching", AIETraceStatus.Running, true),
        "done" to Expected("Researched in 3 steps", AIETraceStatus.Done, false),
        "error" to Expected("Researched in 2 steps", AIETraceStatus.Done, true),
        "unicode" to Expected("Researching", AIETraceStatus.Running, true),
    )

    private fun chain(running: Boolean? = null, title: String? = null, defaultOpen: Boolean? = null, steps: Int = 1) =
        AIEChainOfThoughtData(
            steps = List(steps) { index ->
                AIEChainOfThoughtStepData(id = "s$index", title = "Step $index")
            },
            running = running,
            title = title,
            defaultOpen = defaultOpen,
        )

    @Test
    fun expectationsCoverEveryFixtureCase() {
        assertEquals(cases.keys, expected.keys)
    }

    @Test
    fun everyFixtureCaseHasItsTitleStatusAndOpenState() {
        cases.forEach { (name, data) ->
            val presentation = aieChainOfThoughtPresentation(data)
            val actual = Expected(presentation.title, presentation.status, aieChainOfThoughtAutoOpen(data))
            assertEquals(expected.getValue(name), actual, name)
        }
    }

    @Test
    fun singularStepCountAndTitleOverride() {
        assertEquals(
            AIEChainOfThoughtPresentation("Researched in 1 step", AIETraceStatus.Done),
            aieChainOfThoughtPresentation(chain(running = false, steps = 1)),
        )
        assertEquals(
            AIEChainOfThoughtPresentation("Checks", AIETraceStatus.Running),
            aieChainOfThoughtPresentation(chain(running = true, title = "Checks")),
        )
    }

    @Test
    fun defaultOpenOverridesRunningAutoOpen() {
        assertEquals(false, aieChainOfThoughtAutoOpen(chain(running = true, defaultOpen = false)))
        assertEquals(true, aieChainOfThoughtAutoOpen(chain(running = false, defaultOpen = true)))
        assertEquals(false, aieChainOfThoughtAutoOpen(chain()))
    }

    @Test
    fun stepStatusMapsToIconAndTraceStatus() {
        assertEquals(
            mapOf(
                AIEStepStatus.COMPLETE to (AIEIconName.CircleCheck to AIETraceStatus.Done),
                AIEStepStatus.RUNNING to (AIEIconName.CircleDot to AIETraceStatus.Running),
                AIEStepStatus.ERROR to (AIEIconName.CircleX to AIETraceStatus.Error),
                AIEStepStatus.PENDING to (AIEIconName.Circle to AIETraceStatus.Pending),
            ),
            AIEStepStatus.entries.associateWith { status ->
                aieChainOfThoughtStepPresentation(status).let { it.icon to it.status }
            },
        )
    }
}
