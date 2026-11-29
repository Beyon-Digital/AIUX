package aiux.elements

import aiux.elements.elements.AIEConfirmationPresentation
import aiux.elements.elements.AIEToolApprovalState
import aiux.elements.elements.aieConfirmationPresentation
import aiux.elements.elements.toData
import aiux.elements.foundation.AIEEvent
import aiux.elements.model.AIEChatPartData
import aiux.elements.model.AIEConfirmationData
import aiux.elements.model.AIEConfirmationState
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

class AIEConfirmationTest {

    private val cases = AIEFixtures.load("confirmation", AIEConfirmationData.serializer())

    // Null while the approval is still asked; otherwise the resolved trace line.
    private val expected = mapOf(
        "approval requested" to null,
        "approval responded" to AIEConfirmationPresentation(
            "Approved: Delete the stale build cache?", approved = true, running = true,
        ),
        "approved" to AIEConfirmationPresentation("Approved: Write to the migration file?", approved = true),
        "denied" to AIEConfirmationPresentation("Denied: Push the branch to origin?", approved = false),
        "expired" to AIEConfirmationPresentation(
            "Expired: Deploy the web bundle to production?", approved = false,
        ),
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
        assertEquals(AIEConfirmationPresentation("Approved: t", approved = true), aieConfirmationPresentation(data))
    }

    @Test
    fun theChatPartPassesToolNameAndInputToItsData() {
        val input = JsonObject(mapOf("path" to JsonPrimitive("/tmp/cache")))
        val data = AIEChatPartData.Confirmation(id = "x", title = "t", toolName = "fs.delete", input = input).toData()
        assertEquals("fs.delete", data.toolName)
        assertEquals(input, data.input)
        // The input is for the approval only; it does not change the resolved line.
        assertEquals(
            AIEConfirmationPresentation("Approved: t", approved = true),
            aieConfirmationPresentation(data.copy(state = AIEConfirmationState.OUTPUT_AVAILABLE, approved = true)),
        )
    }

    @Test
    fun resolvedLabelReplacesTheDefaultLabel() {
        val data = AIEConfirmationData(
            id = "x",
            title = "t",
            state = AIEConfirmationState.OUTPUT_DENIED,
            approved = false,
            resolvedLabel = "Expired",
        )
        assertEquals(AIEConfirmationPresentation("Expired: t", approved = false), aieConfirmationPresentation(data))
    }

    @Test
    fun emptyTitleShowsOnlyTheLabel() {
        val data = AIEConfirmationData(id = "x", title = "", state = AIEConfirmationState.OUTPUT_AVAILABLE, approved = true)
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
        assertEquals(AIEConfirmationPresentation("Denied: t", approved = false), aieConfirmationPresentation(data))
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
