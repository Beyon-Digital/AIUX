package aiux.elements

import aiux.elements.elements.AIEConfirmationPresentation
import aiux.elements.elements.AIEToolApprovalState
import aiux.elements.elements.aieConfirmationPresentation
import aiux.elements.foundation.AIEEvent
import aiux.elements.model.AIEConfirmationData
import aiux.elements.model.AIEConfirmationState
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

class AIEConfirmationTest {

    private val cases = AIEFixtures.load("confirmation", AIEConfirmationData.serializer())

    // Null while the approval is still asked; otherwise the resolved trace line.
    private val expected = mapOf(
        "approval requested" to null,
        "approval responded" to AIEConfirmationPresentation("Approved", approved = true, running = true),
        "approved" to AIEConfirmationPresentation("Approved", approved = true),
        "denied" to AIEConfirmationPresentation("Denied", approved = false),
    )

    @Test
    fun expectationsCoverEveryFixtureCaseAndState() {
        assertEquals(cases.keys, expected.keys)
        assertEquals(AIEConfirmationState.entries.toSet(), cases.values.map { it.state }.toSet())
    }

    @Test
    fun everyCaseResolvesToItsLine() {
        cases.forEach { (name, data) ->
            assertEquals(expected.getValue(name), aieConfirmationPresentation(data), name)
        }
    }

    @Test
    fun aMissingApprovedFlagCountsAsApproved() {
        val data = AIEConfirmationData(id = "x", title = "t", state = AIEConfirmationState.OUTPUT_AVAILABLE)
        assertEquals(AIEConfirmationPresentation("Approved", approved = true), aieConfirmationPresentation(data))
    }

    @Test
    fun deniedOutputIsDeniedEvenIfTheFlagSaysApproved() {
        val data = AIEConfirmationData(
            id = "x",
            title = "t",
            state = AIEConfirmationState.OUTPUT_DENIED,
            approved = true,
        )
        assertEquals(AIEConfirmationPresentation("Denied", approved = false), aieConfirmationPresentation(data))
    }

    @Test
    fun askingApprovalEchoesItsIdAndDecidesOnce() {
        val data = cases.getValue("approval requested")
        assertNull(aieConfirmationPresentation(data))

        val events = mutableListOf<AIEEvent>()
        var haptics = 0
        val state = AIEToolApprovalState()
        state.resolve(data.id, approved = true, events::add) { haptics++ }
        state.resolve(data.id, approved = false, events::add) { haptics++ }

        assertEquals(
            listOf(AIEEvent.of("aiux.approval.resolve", "approvalId" to "ap-101", "decision" to "approved")),
            events,
        )
        assertEquals(1, haptics)
    }
}
