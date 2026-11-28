package aiux.elements.foundation

import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive

/** Shared decoder: unknown fields ignored, unknown enum values fall back to defaults. */
val AIEJson = Json {
    ignoreUnknownKeys = true
    coerceInputValues = true
    explicitNulls = false
}

/** Every interaction leaves an element as an action id plus payload (design/actions.json). */
@Serializable
data class AIEEvent(
    val action: String,
    val payload: JsonObject = JsonObject(emptyMap()),
) {
    /**
     * This event with the `messageId` and `partId` of the chat part that raised it. Blank ids are
     * left out, and fields the payload already holds are kept.
     */
    fun fromPart(messageId: String?, partId: String?): AIEEvent {
        val target = listOf("messageId" to messageId, "partId" to partId)
            .filter { !it.second.isNullOrEmpty() }
            .associate { (key, id) -> key to JsonPrimitive(id) }
        return copy(payload = JsonObject(target + payload))
    }

    companion object {
        /** `AIEEvent.of("aiux.file.select", "path" to path)`. Null values are omitted. */
        fun of(action: String, vararg fields: Pair<String, Any?>): AIEEvent =
            AIEEvent(action, JsonObject(fields.filter { it.second != null }.associate { (k, v) -> k to toJson(v) }))

        private fun toJson(value: Any?): JsonElement = when (value) {
            null -> JsonNull
            is JsonElement -> value
            is Boolean -> JsonPrimitive(value)
            is Number -> JsonPrimitive(value)
            is Iterable<*> -> kotlinx.serialization.json.JsonArray(value.map(::toJson))
            else -> JsonPrimitive(value.toString())
        }
    }
}

typealias AIEEventHandler = (AIEEvent) -> Unit
