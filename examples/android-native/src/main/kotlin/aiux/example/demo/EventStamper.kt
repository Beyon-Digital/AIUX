package aiux.example.demo

import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put

/** Wraps script payloads in the protocol envelope: ids, contiguous sequence, timestamp, version. */
class EventStamper(
    private val sessionId: String,
    private val protocolVersion: String = "0.2",
    private val clock: () -> String = ::utcNow,
) {
    private var sequence = 0L
    private var eventCount = 0L

    /** Sequence numbers restart at zero, matching `AIUXSessionStore.reset()`. */
    fun reset() {
        sequence = 0L
    }

    fun envelope(type: String, payload: JsonObject): String {
        eventCount += 1
        val stampedPayload = if ("protocolVersion" in payload) {
            payload
        } else {
            JsonObject(payload + ("protocolVersion" to JsonPrimitive(protocolVersion)))
        }
        val event = buildJsonObject {
            put("eventId", "demo-$eventCount")
            put("sessionId", sessionId)
            put("sequence", sequence)
            put("timestamp", clock())
            put("type", type)
            put("protocolVersion", protocolVersion)
            put("payload", stampedPayload)
        }
        sequence += 1
        return event.toString()
    }
}

/** RFC 3339 UTC timestamp with milliseconds. `java.time` is avoided: minSdk is 24. */
fun utcNow(): String = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss.SSS'Z'", Locale.US)
    .apply { timeZone = TimeZone.getTimeZone("UTC") }
    .format(Date())
