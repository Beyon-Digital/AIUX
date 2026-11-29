package aiux.example.demo

import kotlinx.coroutines.delay
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive

/**
 * Plays a script through [emit] with real delays. [awaitDecision] suspends until the reader
 * resolves an approval and returns `approved` or `rejected`. Cancelling the calling coroutine
 * stops the timers; [cancelEvents] then gives the events that close out the stopped run.
 */
class ScriptRunner(
    private val emit: suspend (type: String, payload: JsonObject) -> Unit,
    private val awaitDecision: suspend (approvalId: String) -> String,
) {
    private val streamingMessages = LinkedHashSet<String>()
    /** The approval the run asked for and has not had resolved. */
    private var pendingApproval: String? = null

    /** Session start: `session.created`, then the intro steps. No user message and no run. */
    suspend fun playIntro(script: DemoScript, sessionId: String, createdAt: String) {
        streamingMessages.clear()
        pendingApproval = null
        emitTracked("session.created", ScriptPlayer.sessionCreated(sessionId, script.title, createdAt))
        play(ScriptPlayer.introSteps(script))
    }

    /**
     * One run: optionally the user's message, `run.started`, the steps, and for an approval
     * turn the approval resolution followed by the matching branch.
     */
    suspend fun runTurn(plan: TurnPlan, includeUserMessage: Boolean = true) {
        if (includeUserMessage) play(plan.userMessage)
        play(listOf(plan.runStarted))
        play(plan.steps)
        val approval = plan.approval ?: return
        val decision = if (awaitDecision(approval.approvalId) == "approved") "approved" else "rejected"
        emitTracked(
            "approval.resolved",
            ScriptPlayer.approvalResolved(approval.approvalId, decision, plan.createdAt),
        )
        play(if (decision == "approved") approval.onApprove else approval.onReject)
    }

    /** Events that close a stopped run. Call after the run's coroutine has finished. */
    fun cancelEvents(runId: String, resolvedAt: String = utcNow()): List<PlayStep.Emit> {
        val events = ScriptPlayer.cancelEvents(runId, streamingMessages.toList(), pendingApproval, resolvedAt)
        streamingMessages.clear()
        pendingApproval = null
        return events
    }

    private suspend fun play(steps: List<PlayStep>) {
        for (step in steps) {
            when (step) {
                is PlayStep.Wait -> if (step.ms > 0) delay(step.ms)
                is PlayStep.Emit -> emitTracked(step.type, step.payload)
            }
        }
    }

    private suspend fun emitTracked(type: String, payload: JsonObject) {
        track(type, payload)
        emit(type, payload)
    }

    private fun track(type: String, payload: JsonObject) {
        when (type) {
            "message.created" -> {
                val message = payload["message"]?.jsonObject ?: return
                if (message.string("status") == "streaming") message.string("id")?.let { streamingMessages += it }
            }
            APPROVAL_REQUESTED ->
                pendingApproval = (payload["approval"] as? JsonObject)?.string("id")
            "approval.resolved" -> pendingApproval = null
            "message.updated" -> {
                val status = payload.string("status")
                val id = payload.string("messageId")
                if (id != null && status != null && status != "streaming") streamingMessages -= id
            }
        }
    }

    private fun JsonObject.string(key: String): String? = (this[key] as? JsonPrimitive)?.content
}
