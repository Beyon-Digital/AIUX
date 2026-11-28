package aiux.example.demo

import java.io.File
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.advanceTimeBy
import kotlinx.coroutines.test.advanceUntilIdle
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive

private const val Scenario = """
{
  "title": "Test script",
  "intro": [
    { "type": "message.created", "payload": { "message": { "id": "intro", "role": "assistant", "status": "complete" } } }
  ],
  "turns": [
    {
      "id": "approve",
      "prompt": "Publish {prompt}",
      "steps": [
        { "delayMs": 10, "type": "message.created", "payload": { "message": { "id": "a-{n}", "role": "assistant", "status": "streaming" } } },
        { "delayMs": 0, "stream": { "messageId": "a-{n}", "partId": "a-{n}-p1", "text": "abcdef", "chunkChars": 2, "everyMs": 100 } },
        { "delayMs": 5, "type": "approval.requested", "payload": { "approval": { "id": "ap-{n}", "prompt": "Publish?", "status": "requested" } } }
      ],
      "onApprove": [ { "type": "message.updated", "payload": { "messageId": "a-{n}", "status": "complete" } }, { "type": "run.completed", "payload": { "runId": "run-{n}" } } ],
      "onReject": [ { "type": "run.cancelled", "payload": { "runId": "run-{n}" } } ]
    },
    {
      "id": "plain",
      "prompt": "Say hi",
      "steps": [ { "type": "message.created", "payload": { "message": { "id": "p-{n}", "role": "assistant", "status": "complete" } } } ]
    }
  ]
}
"""

private fun turns(): List<DemoTurn> = DemoScriptParser.parse(Scenario).turns

class ScriptPlayerTest {
    @Test
    fun shipped_scenario_parses_and_plays_every_turn_to_an_end() {
        val file = File(System.getProperty("user.dir"), "../../design/fixtures/demo/scenario.json").canonicalFile
        val script = DemoScriptParser.parse(file.readText())
        assertTrue(script.turns.size >= 2, "scenario should have several turns")
        script.turns.forEachIndexed { i, turn ->
            val plan = ScriptPlayer.planTurn(turn, i + 1, turn.prompt, "t")
            assertEquals("run-${i + 1}", plan.runId)
        }
    }

    @Test
    fun exact_prompt_match_wins_otherwise_the_next_turn_wraps() {
        val turns = listOf("A", "B", "C").map { DemoTurn(it, it, it, emptyList(), null) }
        assertEquals(1, ScriptPlayer.selectTurn(turns, "B", lastStarted = 2))
        assertEquals(0, ScriptPlayer.selectTurn(turns, "unknown", lastStarted = -1))
        assertEquals(0, ScriptPlayer.selectTurn(turns, "unknown", lastStarted = 2))
        assertEquals(2, ScriptPlayer.selectTurn(turns, "unknown", lastStarted = 1))
        assertEquals(0, ScriptPlayer.selectTurn(turns, "A", lastStarted = 2))
    }

    @Test
    fun placeholders_are_filled_in_nested_payloads_and_stream_text() {
        val plan = ScriptPlayer.planTurn(turns()[0], turnNumber = 3, text = "inv-9", createdAt = "t")
        val first = plan.steps.filterIsInstance<PlayStep.Emit>().first()
        assertEquals("a-3", first.payload["message"]!!.jsonObject["id"]!!.jsonPrimitive.content)
        assertEquals("ap-3", assertNotNull(plan.approval).approvalId)
        assertEquals("run-3", plan.runId)
        val text = plan.steps.filterIsInstance<PlayStep.Emit>().filter { it.type == "text.delta" }
        assertEquals("a-3", text.first().payload["messageId"]!!.jsonPrimitive.content)
        assertEquals("a-3-p1", text.first().payload["partId"]!!.jsonPrimitive.content)
    }

    @Test
    fun prompt_placeholder_uses_the_reader_text() {
        assertEquals("Publish inv-9 now", ScriptPlayer.fill("Publish {prompt} now", 1, "inv-9"))
        val payload = ScriptPlayer.substitute(
            JsonObject(mapOf("text" to JsonPrimitive("{prompt} #{n}"), "count" to JsonPrimitive(4))),
            turnNumber = 2,
            text = "x",
        ).jsonObject
        assertEquals("x #2", payload["text"]!!.jsonPrimitive.content)
        assertEquals("4", payload["count"]!!.jsonPrimitive.content)
    }

    @Test
    fun chunks_never_split_a_code_point() {
        val chunks = ScriptPlayer.chunkText("ab😀cd", chunkChars = 2)
        assertEquals(listOf("ab", "😀c", "d"), chunks)
        assertEquals("ab😀cd", chunks.joinToString(""))
        assertEquals(listOf("a", "b", "c"), ScriptPlayer.chunkText("abc", 1))
    }

    @Test
    fun stream_defaults_and_approval_shape_are_parsed() {
        val script = DemoScriptParser.parse(Scenario)
        val stream = script.turns[0].steps[1] as DemoStep.Stream
        assertEquals(2, stream.chunkChars)
        assertEquals(100L, stream.everyMs)
        assertNotNull(script.turns[0].approval)
        assertNull(script.turns[1].approval)
    }

    @Test
    fun parser_rejects_branches_without_a_trailing_approval() {
        val noApproval = Scenario.replace("\"approval.requested\"", "\"part.added\"")
        assertFailsWith<IllegalArgumentException> { DemoScriptParser.parse(noApproval) }
        val missingBranch = Scenario.replace("\"onReject\": [ { \"type\": \"run.cancelled\", \"payload\": { \"runId\": \"run-{n}\" } } ]", "")
        assertFailsWith<IllegalArgumentException> { DemoScriptParser.parse(missingBranch) }
    }

    @Test
    fun parser_rejects_a_turn_without_a_prompt() {
        val bad = """{"turns":[{"id":"x","steps":[]}]}"""
        val error = assertFailsWith<IllegalArgumentException> { DemoScriptParser.parse(bad) }
        assertTrue(error.message!!.contains("prompt"), error.message)
    }

    @Test
    @OptIn(ExperimentalCoroutinesApi::class)
    fun approve_branch_resolves_then_plays_only_the_approve_steps() = runTest {
        val events = mutableListOf<Pair<String, JsonObject>>()
        val runner = ScriptRunner(
            emit = { type, payload -> events += type to payload },
            awaitDecision = { id -> assertEquals("ap-1", id); "approved" },
        )
        runner.runTurn(ScriptPlayer.planTurn(turns()[0], 1, "inv-9", "t"))

        val types = events.map { it.first }
        assertEquals(
            listOf(
                "message.created", "part.added", // user message
                "run.started",
                "message.created", "text.delta", "text.delta", "text.delta", "approval.requested",
                "approval.resolved", "message.updated", "run.completed",
            ),
            types,
        )
        val resolved = events.first { it.first == "approval.resolved" }.second
        assertEquals("approved", resolved["resolution"]!!.jsonObject["decision"]!!.jsonPrimitive.content)
        assertFalse(types.contains("run.cancelled"))
    }

    @Test
    @OptIn(ExperimentalCoroutinesApi::class)
    fun reject_branch_plays_only_the_reject_steps() = runTest {
        val events = mutableListOf<Pair<String, JsonObject>>()
        val runner = ScriptRunner(
            emit = { type, payload -> events += type to payload },
            awaitDecision = { "rejected" },
        )
        runner.runTurn(ScriptPlayer.planTurn(turns()[0], 1, "inv-9", "t"))

        val types = events.map { it.first }
        assertEquals("approval.resolved", types[types.indexOf("approval.requested") + 1])
        assertEquals("run.cancelled", types.last())
        assertFalse(types.contains("run.completed"))
        val resolved = events.first { it.first == "approval.resolved" }.second
        assertEquals("rejected", resolved["resolution"]!!.jsonObject["decision"]!!.jsonPrimitive.content)
    }

    @Test
    @OptIn(ExperimentalCoroutinesApi::class)
    fun stop_mid_stream_cancels_the_open_message_then_the_run() = runTest {
        val events = mutableListOf<Pair<String, JsonObject>>()
        val runner = ScriptRunner(
            emit = { type, payload -> events += type to payload },
            awaitDecision = { "approved" },
        )
        val plan = ScriptPlayer.planTurn(turns()[0], 1, "inv-9", "t")
        val run = launch { runner.runTurn(plan) }
        advanceTimeBy(150)
        run.cancel()
        run.join()

        val deltasBeforeStop = events.count { it.first == "text.delta" }
        assertTrue(deltasBeforeStop in 1..2, "expected a partial stream, got $deltasBeforeStop deltas")
        val closing = runner.cancelEvents("run-1")
        assertEquals(listOf("message.updated", "run.cancelled"), closing.map { it.type })
        assertEquals("a-1", closing[0].payload["messageId"]!!.jsonPrimitive.content)
        assertEquals("cancelled", closing[0].payload["status"]!!.jsonPrimitive.content)
        assertTrue(runner.cancelEvents("run-1").size == 1, "open messages are cleared after a stop")
    }

    @Test
    @OptIn(ExperimentalCoroutinesApi::class)
    fun stop_at_an_approval_expires_it_before_cancelling() = runTest {
        val runner = ScriptRunner(emit = { _, _ -> }, awaitDecision = { awaitCancellation() })
        val run = launch { runner.runTurn(ScriptPlayer.planTurn(turns()[0], 1, "inv-9", "t")) }
        advanceUntilIdle()
        run.cancel()
        run.join()

        val closing = runner.cancelEvents("run-1", resolvedAt = "later")
        assertEquals(listOf("approval.resolved", "message.updated", "run.cancelled"), closing.map { it.type })
        assertEquals("ap-1", closing[0].payload["approvalId"]!!.jsonPrimitive.content)
        val resolution = closing[0].payload["resolution"]!!.jsonObject
        assertEquals("expired", resolution["decision"]!!.jsonPrimitive.content)
        assertEquals("later", resolution["resolvedAt"]!!.jsonPrimitive.content)
        assertEquals(listOf("run.cancelled"), runner.cancelEvents("run-1").map { it.type })
    }

    @Test
    @OptIn(ExperimentalCoroutinesApi::class)
    fun an_answered_approval_is_not_expired_by_a_later_stop() = runTest {
        val runner = ScriptRunner(emit = { _, _ -> }, awaitDecision = { "approved" })
        runner.runTurn(ScriptPlayer.planTurn(turns()[0], 1, "inv-9", "t"))
        assertEquals(listOf("run.cancelled"), runner.cancelEvents("run-1").map { it.type })
    }

    @Test
    @OptIn(ExperimentalCoroutinesApi::class)
    fun a_retry_replays_the_run_without_the_user_message() = runTest {
        val events = mutableListOf<String>()
        val runner = ScriptRunner(
            emit = { type, _ -> events += type },
            awaitDecision = { "approved" },
        )
        runner.runTurn(ScriptPlayer.planTurn(turns()[1], 2, "Say hi", "t"), includeUserMessage = false)
        assertEquals(listOf("run.started", "message.created"), events)
    }

    @Test
    @OptIn(ExperimentalCoroutinesApi::class)
    fun intro_plays_session_created_then_the_intro_steps() = runTest {
        val events = mutableListOf<Pair<String, JsonObject>>()
        val runner = ScriptRunner(emit = { t, p -> events += t to p }, awaitDecision = { "approved" })
        runner.playIntro(DemoScriptParser.parse(Scenario), sessionId = "s1", createdAt = "2026-01-01T00:00:00.000Z")
        assertEquals(listOf("session.created", "message.created"), events.map { it.first })
        val session = events[0].second["session"]!!.jsonObject
        assertEquals("Test script", session["title"]!!.jsonPrimitive.content)
    }

    @Test
    fun stamper_numbers_events_contiguously_and_restarts_after_reset() {
        val stamper = EventStamper("s1", clock = { "2026-01-01T00:00:00.000Z" })
        val first = (0 until 3).map { stamper.envelope("run.started", JsonObject(mapOf("runId" to JsonPrimitive("r")))) }
        val sequences = first.map { kotlinx.serialization.json.Json.parseToJsonElement(it).jsonObject["sequence"]!!.jsonPrimitive.content }
        assertEquals(listOf("0", "1", "2"), sequences)
        stamper.reset()
        val after = kotlinx.serialization.json.Json.parseToJsonElement(stamper.envelope("run.started", JsonObject(emptyMap()))).jsonObject
        assertEquals("0", after["sequence"]!!.jsonPrimitive.content)
        assertEquals("0.2", after["protocolVersion"]!!.jsonPrimitive.content)
        assertEquals("0.2", after["payload"]!!.jsonObject["protocolVersion"]!!.jsonPrimitive.content)
        assertNotNull(after["eventId"])
    }
}
