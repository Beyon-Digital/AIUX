package aiux.elements

import aiux.elements.elements.aiePlanPresentation
import aiux.elements.elements.aieStepIcon
import aiux.elements.elements.aieStepTraceStatus
import aiux.elements.icons.AIEIconName
import aiux.elements.model.AIEPlanData
import aiux.elements.model.AIEStepStatus
import aiux.elements.primitives.AIETraceStatus
import kotlin.test.Test
import kotlin.test.assertEquals

class AIEPlanTest {

    private val cases = AIEFixtures.load("plan", AIEPlanData.serializer())

    private data class Expected(
        val title: String,
        val description: String,
        val status: AIETraceStatus,
        val autoOpen: Boolean,
    )

    private val expected = mapOf(
        "streaming" to Expected("Plan: Migrate the billing webhooks", "1 of 3 done", AIETraceStatus.Running, true),
        "complete" to Expected("Plan: Rename the date helpers", "3 of 3 done", AIETraceStatus.Done, true),
        "error" to Expected("Plan: Apply the orders schema change", "1 of 3 done", AIETraceStatus.Done, true),
        "unicode" to Expected("Plan: Mise à jour du schéma 数据库更新", "1 of 2 done", AIETraceStatus.Done, true),
    )

    @Test
    fun expectationsCoverEveryFixtureCase() {
        assertEquals(cases.keys, expected.keys)
    }

    @Test
    fun everyFixtureCaseHasItsTitleProgressAndStatus() {
        cases.forEach { (name, data) ->
            val presentation = aiePlanPresentation(data)
            val actual = Expected(
                presentation.title,
                presentation.description,
                presentation.status,
                data.defaultOpen ?: true,
            )
            assertEquals(expected.getValue(name), actual, name)
        }
    }

    @Test
    fun stepStatusMapsToTraceStatusAndIcon() {
        assertEquals(
            mapOf(
                AIEStepStatus.PENDING to AIETraceStatus.Pending,
                AIEStepStatus.RUNNING to AIETraceStatus.Running,
                AIEStepStatus.COMPLETE to AIETraceStatus.Done,
                AIEStepStatus.ERROR to AIETraceStatus.Error,
            ),
            AIEStepStatus.entries.associateWith { aieStepTraceStatus(it) },
        )
        assertEquals(
            listOf(
                AIEIconName.CircleCheck,
                AIEIconName.CircleDot,
                AIEIconName.CircleX,
                AIEIconName.Circle,
            ),
            listOf(
                AIEStepStatus.COMPLETE,
                AIEStepStatus.RUNNING,
                AIEStepStatus.ERROR,
                AIEStepStatus.PENDING,
            ).map { aieStepIcon(it) },
        )
    }
}
