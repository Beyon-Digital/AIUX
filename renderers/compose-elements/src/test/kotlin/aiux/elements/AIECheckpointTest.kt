package aiux.elements

import aiux.elements.elements.aieCheckpointRestoreEvent
import aiux.elements.foundation.AIEEvent
import aiux.elements.model.AIECheckpointData
import kotlin.test.Test
import kotlin.test.assertEquals

class AIECheckpointTest {

    private val cases = AIEFixtures.load("checkpoint", AIECheckpointData.serializer())

    private data class Expected(val label: String, val restore: AIEEvent)

    private val expected = mapOf(
        "default" to Expected(
            "Before refactoring the auth module",
            AIEEvent.of("aiux.checkpoint.restore", "checkpointId" to "cp-01"),
        ),
        "long label" to Expected(
            "After the first migration run, before rewriting the billing webhook handler and updating the fixtures that depend on it",
            AIEEvent.of("aiux.checkpoint.restore", "checkpointId" to "cp-02"),
        ),
        "unicode" to Expected(
            "Avant la migration du schéma 数据库迁移前",
            AIEEvent.of("aiux.checkpoint.restore", "checkpointId" to "cp-03"),
        ),
    )

    @Test
    fun expectationsCoverEveryFixtureCase() {
        assertEquals(cases.keys, expected.keys)
    }

    @Test
    fun everyCaseKeepsItsLabelAndRestoresItsId() {
        cases.forEach { (name, data) ->
            val want = expected.getValue(name)
            assertEquals(want.label, data.label, name)
            assertEquals(want.restore, aieCheckpointRestoreEvent(data), name)
        }
    }
}
