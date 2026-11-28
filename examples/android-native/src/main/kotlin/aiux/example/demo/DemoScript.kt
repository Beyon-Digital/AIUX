package aiux.example.demo

import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.longOrNull
import kotlinx.serialization.json.intOrNull

/** Event type that ends a turn with an approval decision. */
const val APPROVAL_REQUESTED = "approval.requested"

/** One scripted step: a protocol event, or text streamed as `text.delta` events. */
sealed interface DemoStep {
    val delayMs: Long

    data class Event(
        override val delayMs: Long,
        val type: String,
        val payload: JsonObject,
    ) : DemoStep

    data class Stream(
        override val delayMs: Long,
        val messageId: String,
        val partId: String,
        val text: String,
        val chunkChars: Int,
        val everyMs: Long,
    ) : DemoStep
}

/** Steps played after the reader approves or rejects a turn's approval request. */
data class ApprovalBranches(
    val onApprove: List<DemoStep>,
    val onReject: List<DemoStep>,
)

/** One reader-triggered run. [approval] is non-null when the steps end with `approval.requested`. */
data class DemoTurn(
    val id: String,
    val label: String,
    val prompt: String,
    val steps: List<DemoStep>,
    val approval: ApprovalBranches?,
)

data class DemoScript(
    val title: String,
    val intro: List<DemoStep>,
    val turns: List<DemoTurn>,
)

/**
 * Parses `scenario.json` (format: design/fixtures/demo/README.md). Errors name the
 * turn and step so a bad script fails at launch, not mid-demo.
 */
object DemoScriptParser {
    fun parse(json: String): DemoScript {
        val root = objectOf(Json.parseToJsonElement(json), "scenario")
        val title = root.string("title", "scenario") ?: "AIUX live demo"
        val intro = root.steps("intro", "intro")
        val turns = arrayAt(root["turns"], "scenario.turns").mapIndexed { i, el -> turn(el, i) }
        require(turns.isNotEmpty()) { "scenario.turns: at least one turn is required" }
        return DemoScript(title, intro, turns)
    }

    private fun turn(el: JsonElement, index: Int): DemoTurn {
        val obj = objectOf(el, "turns[$index]")
        val id = obj.string("id", "turns[$index]") ?: "turn-${index + 1}"
        val where = "turn \"$id\""
        val prompt = obj.string("prompt", where) ?: throw IllegalArgumentException("$where: missing \"prompt\"")
        require(prompt.isNotBlank()) { "$where: prompt is blank" }
        val steps = obj.steps("steps", where)
        val endsInApproval = steps.lastOrNull().let { it is DemoStep.Event && it.type == APPROVAL_REQUESTED }
        require(steps.none { it is DemoStep.Event && it.type == APPROVAL_REQUESTED } || endsInApproval) {
            "$where: approval.requested must be the last step"
        }
        val hasBranches = obj["onApprove"] != null || obj["onReject"] != null
        require(endsInApproval == hasBranches) {
            "$where: onApprove and onReject go together with a trailing approval.requested step"
        }
        val approval = if (endsInApproval) {
            require(obj["onApprove"] != null && obj["onReject"] != null) {
                "$where: approval.requested needs both onApprove and onReject"
            }
            ApprovalBranches(
                onApprove = obj.steps("onApprove", where),
                onReject = obj.steps("onReject", where),
            )
        } else {
            null
        }
        return DemoTurn(
            id = id,
            label = obj.string("label", where) ?: id,
            prompt = prompt,
            steps = steps,
            approval = approval,
        )
    }

    private fun step(el: JsonElement, where: String): DemoStep {
        val obj = objectOf(el, where)
        val delay = obj.long("delayMs", where, default = 0L)
        require(delay >= 0) { "$where: delayMs must not be negative" }
        obj["stream"]?.let { streamEl ->
            val s = objectOf(streamEl, "$where stream")
            val chunk = s.long("chunkChars", where, default = 6L).toInt()
            require(chunk > 0) { "$where: chunkChars must be positive" }
            val everyMs = s.long("everyMs", where, default = 30L)
            require(everyMs >= 0) { "$where: everyMs must not be negative" }
            return DemoStep.Stream(
                delayMs = delay,
                messageId = s.string("messageId", where) ?: throw IllegalArgumentException("$where: stream needs messageId"),
                partId = s.string("partId", where) ?: throw IllegalArgumentException("$where: stream needs partId"),
                text = s.string("text", where) ?: throw IllegalArgumentException("$where: stream needs text"),
                chunkChars = chunk,
                everyMs = everyMs,
            )
        }
        val type = obj.string("type", where) ?: throw IllegalArgumentException("$where: step needs \"type\" or \"stream\"")
        val payload = obj["payload"]?.let { objectOf(it, "$where payload") } ?: JsonObject(emptyMap())
        return DemoStep.Event(delay, type, payload)
    }

    private fun JsonObject.steps(key: String, where: String): List<DemoStep> {
        val list = this[key] ?: return emptyList()
        return arrayAt(list, "$where.$key").mapIndexed { i, el -> step(el, "$where $key[$i]") }
    }

    private fun objectOf(el: JsonElement, where: String): JsonObject =
        el as? JsonObject ?: throw IllegalArgumentException("$where: expected an object")

    private fun arrayAt(el: JsonElement?, where: String): List<JsonElement> =
        (el as? JsonArray ?: throw IllegalArgumentException("$where: expected an array")).toList()

    private fun JsonObject.string(key: String, where: String): String? {
        val value = this[key] ?: return null
        val primitive = value as? JsonPrimitive
        require(primitive != null && primitive.isString) { "$where: \"$key\" must be a string" }
        return primitive.content
    }

    private fun JsonObject.long(key: String, where: String, default: Long): Long {
        val value = this[key] ?: return default
        return (value as? JsonPrimitive)?.longOrNull
            ?: (value as? JsonPrimitive)?.intOrNull?.toLong()
            ?: throw IllegalArgumentException("$where: \"$key\" must be a number")
    }
}
