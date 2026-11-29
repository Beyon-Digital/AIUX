package aiux.example.demo

import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlinx.serialization.json.put
import kotlinx.serialization.json.putJsonObject

/** What the runner does next: wait, or emit one protocol event. */
sealed interface PlayStep {
    data class Wait(val ms: Long) : PlayStep
    data class Emit(val type: String, val payload: JsonObject) : PlayStep
}

/** A turn with its placeholders filled in. Built by [ScriptPlayer.planTurn]. */
data class TurnPlan(
    val turnNumber: Int,
    val runId: String,
    val userMessage: List<PlayStep>,
    val runStarted: PlayStep,
    val steps: List<PlayStep>,
    val approval: PlannedApproval?,
    val createdAt: String,
)

data class PlannedApproval(
    val approvalId: String,
    val onApprove: List<PlayStep>,
    val onReject: List<PlayStep>,
)

/** Pure script logic: turn selection, placeholder substitution and step expansion. No coroutines. */
object ScriptPlayer {
    /**
     * Turn a sent text starts. An exact prompt match wins (a pressed suggestion); otherwise
     * the turn after [lastStarted] (-1 before any turn), wrapping around.
     */
    fun selectTurn(turns: List<DemoTurn>, text: String, lastStarted: Int): Int {
        require(turns.isNotEmpty()) { "script has no turns" }
        val exact = turns.indexOfFirst { it.prompt == text }
        if (exact >= 0) return exact
        return (lastStarted + 1).mod(turns.size)
    }

    fun introSteps(script: DemoScript): List<PlayStep> = expand(script.intro, turnNumber = 0, text = "")

    fun sessionCreated(sessionId: String, title: String, createdAt: String): JsonObject = buildJsonObject {
        putJsonObject("session") {
            put("id", sessionId)
            put("title", title)
            put("createdAt", createdAt)
        }
    }

    fun planTurn(turn: DemoTurn, turnNumber: Int, text: String, createdAt: String): TurnPlan {
        val userId = "user-$turnNumber"
        val userMessage = listOf(
            PlayStep.Emit("message.created", buildJsonObject {
                putJsonObject("message") {
                    put("id", userId)
                    put("role", "user")
                    put("status", "complete")
                }
            }),
            PlayStep.Emit("part.added", buildJsonObject {
                put("messageId", userId)
                putJsonObject("part") {
                    put("id", "$userId-p1")
                    put("type", "text")
                    put("text", text)
                }
            }),
        )
        val runStarted = PlayStep.Emit("run.started", buildJsonObject {
            putJsonObject("run") {
                put("id", runId(turnNumber))
                put("status", "running")
                put("startedAt", createdAt)
            }
        })
        val steps = expand(turn.steps, turnNumber, text)
        val approval = turn.approval?.let { branches ->
            val requested = steps.last() as PlayStep.Emit
            PlannedApproval(
                approvalId = approvalIdOf(requested.payload)
                    ?: error("approval.requested without approval.id in turn \"${turn.id}\""),
                onApprove = expand(branches.onApprove, turnNumber, text),
                onReject = expand(branches.onReject, turnNumber, text),
            )
        }
        return TurnPlan(turnNumber, runId(turnNumber), userMessage, runStarted, steps, approval, createdAt)
    }

    fun runId(turnNumber: Int): String = "run-$turnNumber"

    fun approvalResolved(approvalId: String, decision: String, resolvedAt: String): JsonObject = buildJsonObject {
        put("approvalId", approvalId)
        putJsonObject("resolution") {
            put("decision", decision)
            put("resolvedBy", "user")
            put("resolvedAt", resolvedAt)
        }
    }

    /**
     * Stop: a pending approval expires, every assistant message still streaming is cancelled,
     * then the run.
     */
    fun cancelEvents(
        runId: String,
        openMessageIds: Collection<String>,
        pendingApprovalId: String? = null,
        resolvedAt: String = "",
    ): List<PlayStep.Emit> =
        listOfNotNull(
            pendingApprovalId?.let {
                PlayStep.Emit("approval.resolved", approvalResolved(it, "expired", resolvedAt))
            },
        ) + openMessageIds.map { id ->
            PlayStep.Emit("message.updated", buildJsonObject {
                put("messageId", id)
                put("status", "cancelled")
            })
        } + PlayStep.Emit("run.cancelled", buildJsonObject {
            put("runId", runId)
            put("reason", "user pressed stop")
        })

    /** Expands steps into waits and emits. Streams become `text.delta` events, [DemoStep.Stream.everyMs] apart. */
    fun expand(steps: List<DemoStep>, turnNumber: Int, text: String): List<PlayStep> = buildList {
        for (step in steps) {
            when (step) {
                is DemoStep.Event -> {
                    add(PlayStep.Wait(step.delayMs))
                    add(PlayStep.Emit(step.type, substitute(step.payload, turnNumber, text).jsonObject))
                }
                is DemoStep.Stream -> {
                    add(PlayStep.Wait(step.delayMs))
                    val messageId = fill(step.messageId, turnNumber, text)
                    val partId = fill(step.partId, turnNumber, text)
                    chunkText(fill(step.text, turnNumber, text), step.chunkChars).forEachIndexed { i, chunk ->
                        if (i > 0) add(PlayStep.Wait(step.everyMs))
                        add(PlayStep.Emit("text.delta", buildJsonObject {
                            put("messageId", messageId)
                            put("partId", partId)
                            put("delta", chunk)
                        }))
                    }
                }
            }
        }
    }

    /** Splits [text] into pieces of at most [chunkChars] characters, never splitting a code point. */
    fun chunkText(text: String, chunkChars: Int): List<String> {
        require(chunkChars > 0) { "chunkChars must be positive" }
        val out = mutableListOf<String>()
        val current = StringBuilder()
        var count = 0
        var i = 0
        while (i < text.length) {
            val codePoint = text.codePointAt(i)
            current.appendCodePoint(codePoint)
            i += Character.charCount(codePoint)
            count += 1
            if (count == chunkChars) {
                out += current.toString()
                current.setLength(0)
                count = 0
            }
        }
        if (current.isNotEmpty()) out += current.toString()
        return out
    }

    /** Replaces `{n}` with the turn number and `{prompt}` with the reader's text, in every string. */
    fun substitute(value: JsonElement, turnNumber: Int, text: String): JsonElement = when (value) {
        is JsonPrimitive -> if (value.isString) JsonPrimitive(fill(value.content, turnNumber, text)) else value
        is JsonObject -> JsonObject(value.mapValues { substitute(it.value, turnNumber, text) })
        is JsonArray -> JsonArray(value.map { substitute(it, turnNumber, text) })
    }

    fun fill(template: String, turnNumber: Int, text: String): String =
        template.replace("{n}", turnNumber.toString()).replace("{prompt}", text)

    private fun approvalIdOf(payload: JsonObject): String? =
        (payload["approval"] as? JsonObject)?.get("id")?.let { (it as? JsonPrimitive)?.content }
}
