package aiux.elements

import aiux.elements.elements.aieQueueItemPresentation
import aiux.elements.elements.aieQueueSections
import aiux.elements.icons.AIEIconName
import aiux.elements.model.AIEQueueData
import aiux.elements.model.AIEQueueItemStatus
import aiux.elements.primitives.AIETraceStatus
import kotlin.test.Test
import kotlin.test.assertEquals

class AIEQueueTest {

    private val cases = AIEFixtures.load("queue", AIEQueueData.serializer())

    /** Item ids in each section, in order. An empty list means the section is hidden. */
    private data class Sections(val todo: List<String>, val completed: List<String>)

    private val expected = mapOf(
        "mixed and streaming" to Sections(
            todo = listOf("q2", "q3", "q4"),
            completed = listOf("q1"),
        ),
        "completed only" to Sections(todo = emptyList(), completed = listOf("q1", "q2")),
        "empty" to Sections(todo = emptyList(), completed = emptyList()),
        "unicode" to Sections(todo = listOf("q1", "q2"), completed = emptyList()),
    )

    @Test
    fun expectationsCoverEveryFixtureCase() {
        assertEquals(cases.keys, expected.keys)
    }

    @Test
    fun itemsSplitIntoTodoAndCompletedInOrder() {
        cases.forEach { (name, data) ->
            val sections = aieQueueSections(data.items)
            val actual = Sections(
                todo = sections.todo.map { it.id },
                completed = sections.completed.map { it.id },
            )
            assertEquals(expected.getValue(name), actual, name)
        }
    }

    @Test
    fun inProgressRunsOnlyWhileStreaming() {
        assertEquals(
            AIETraceStatus.Running,
            aieQueueItemPresentation(AIEQueueItemStatus.IN_PROGRESS, streaming = true).status,
        )
        val settled = aieQueueItemPresentation(AIEQueueItemStatus.IN_PROGRESS, streaming = false)
        assertEquals(AIEIconName.CircleDot, settled.icon)
        assertEquals(AIETraceStatus.Done, settled.status)
    }

    @Test
    fun statusesMapToIconAndTraceStatus() {
        assertEquals(
            Pair(AIEIconName.CircleCheck, AIETraceStatus.Done),
            aieQueueItemPresentation(AIEQueueItemStatus.COMPLETED, streaming = true).let { it.icon to it.status },
        )
        assertEquals(
            Pair(AIEIconName.Circle, AIETraceStatus.Done),
            aieQueueItemPresentation(AIEQueueItemStatus.PENDING, streaming = true).let { it.icon to it.status },
        )
    }
}
