package aiux.example

import aiux.compose.AIUXSessionStore
import aiux.compose.model.AIUXAction
import aiux.compose.model.AIUXActions
import aiux.example.demo.DemoScript
import aiux.example.demo.EventStamper
import aiux.example.demo.ScriptPlayer
import aiux.example.demo.ScriptRunner
import aiux.example.demo.TurnPlan
import aiux.example.demo.APPROVAL_REQUESTED
import aiux.example.demo.utcNow
import android.util.Log
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive

/**
 * Drives the scripted demo through the real Rust core. The runner produces events, this
 * controller stamps and dispatches them, and host actions (send, stop, approve, restart)
 * flow back in through [onAction]. Actions only flow upward; the core never calls out.
 */
class DemoController(private val script: DemoScript) {
    val store: AIUXSessionStore = AIUXSessionStore.create("""{"sessionId":"$SessionId"}""")

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)
    private val stamper = EventStamper(SessionId, clock = ::utcNow)
    // Stamping and dispatch happen under one lock, so a stopped run can never leave a
    // sequence number unsent (the core would stall on the gap).
    private val emitMutex = Mutex()
    private val pendingApprovals = mutableMapOf<String, CompletableDeferred<String>>()
    private val runner = ScriptRunner(emit = ::emit, awaitDecision = ::awaitDecision)

    private var job: Job? = null
    private var activeRunId: String? = null
    private var lastTurnIndex = -1
    private var lastText: String? = null
    private var readoutJob: Job? = null

    private val _readout = MutableStateFlow<String?>(null)
    /** Last host action the demo does not play itself, shown briefly. */
    val readout: StateFlow<String?> = _readout.asStateFlow()

    /** Starts a fresh session with the intro. [autoplay] also starts the first turn after it. */
    fun restart(autoplay: Boolean = false) {
        val previous = job
        activeRunId = null
        pendingApprovals.values.forEach { it.cancel() }
        pendingApprovals.clear()
        job = scope.launch {
            previous?.cancelAndJoin()
            withContext(NonCancellable) {
                emitMutex.withLock {
                    store.reset()
                    stamper.reset()
                }
            }
            runner.playIntro(script, SessionId, utcNow())
            if (autoplay) playTurn(0, script.turns.first().prompt, includeUserMessage = true)
        }
    }

    fun onAction(action: AIUXAction) {
        when (action.id) {
            AIUXActions.COMPOSER_SEND -> action.payload.text("text")?.let(::sendPrompt)
            AIUXActions.SUGGESTION_SELECT -> action.payload.text("prompt")?.let(::sendPrompt)
            AIUXActions.COMPOSER_CANCEL -> stopRun()
            AIUXActions.APPROVAL_RESOLVE -> {
                val id = action.payload.text("approvalId") ?: return
                val decision = action.payload.text("decision") ?: return
                pendingApprovals[id]?.complete(decision)
            }
            AIUXActions.ERROR_RETRY -> retryTurn()
            AIUXActions.CHECKPOINT_RESTORE -> restart()
            AIUXActions.COMPOSER_CHANGE -> Unit // fires per keystroke; not worth a readout
            else -> showReadout(action)
        }
    }

    /** Sends a reader's text: starts the matching turn unless a run is already active. */
    fun sendPrompt(text: String) {
        if (job?.isActive == true) return
        val index = ScriptPlayer.selectTurn(script.turns, text, lastTurnIndex)
        job = scope.launch { playTurn(index, text, includeUserMessage = true) }
    }

    private fun retryTurn() {
        val text = lastText ?: return
        if (job?.isActive == true) return
        job = scope.launch { playTurn(lastTurnIndex, text, includeUserMessage = false) }
    }

    private suspend fun playTurn(index: Int, text: String, includeUserMessage: Boolean) {
        lastTurnIndex = index
        lastText = text
        val plan: TurnPlan = ScriptPlayer.planTurn(script.turns[index], index + 1, text, utcNow())
        activeRunId = plan.runId
        try {
            runner.runTurn(plan, includeUserMessage)
        } finally {
            if (activeRunId == plan.runId) activeRunId = null
        }
    }

    private fun stopRun() {
        val runId = activeRunId ?: return
        val running = job ?: return
        activeRunId = null
        pendingApprovals.values.forEach { it.cancel() }
        pendingApprovals.clear()
        scope.launch {
            running.cancelAndJoin()
            runner.cancelEvents(runId).forEach { event -> emit(event.type, event.payload) }
        }
    }

    /** Stamps, then dispatches under [emitMutex]. Non-cancellable so a stop never drops an event. */
    private suspend fun emit(type: String, payload: JsonObject) {
        withContext(NonCancellable) {
            emitMutex.withLock {
                if (type == APPROVAL_REQUESTED) {
                    approvalIdOf(payload)?.let { pendingApprovals.getOrPut(it) { CompletableDeferred() } }
                }
                store.dispatch(stamper.envelope(type, payload)).onFailure {
                    Log.e(TAG, "dispatch $type failed", it)
                }
            }
        }
    }

    private suspend fun awaitDecision(approvalId: String): String {
        val decision = pendingApprovals.getOrPut(approvalId) { CompletableDeferred() }
        return try {
            decision.await()
        } finally {
            pendingApprovals.remove(approvalId)
        }
    }

    private fun showReadout(action: AIUXAction) {
        val payload = if (action.payload.isEmpty()) "" else " ${action.payload}"
        _readout.value = "Host received ${action.id.removePrefix("aiux.")}$payload".take(MaxReadoutChars)
        readoutJob?.cancel()
        readoutJob = scope.launch {
            delay(ReadoutMillis)
            _readout.value = null
        }
    }

    fun close() {
        scope.cancel()
        store.close()
    }

    private fun approvalIdOf(payload: JsonObject): String? =
        (payload["approval"] as? JsonObject)?.text("id")

    private fun JsonObject.text(key: String): String? = (this[key] as? JsonPrimitive)?.content

    private companion object {
        const val TAG = "AIUXDemo"
        const val SessionId = "s1"
        const val ReadoutMillis = 4_000L
        const val MaxReadoutChars = 140
    }
}
