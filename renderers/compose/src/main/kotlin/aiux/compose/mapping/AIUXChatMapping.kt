package aiux.compose.mapping

import aiux.compose.model.AIApprovalStatus
import aiux.compose.model.AIMessageStatus
import aiux.compose.model.AIRole
import aiux.compose.model.AIRunStatus
import aiux.compose.model.AIToolStatus
import aiux.compose.model.AIUXApproval
import aiux.compose.model.AIUXAttachment
import aiux.compose.model.AIUXAttachmentState
import aiux.compose.model.AIUXCapability
import aiux.compose.model.AIUXCitation
import aiux.compose.model.AIUXFileEntryKind
import aiux.compose.model.AIUXMessage
import aiux.compose.model.AIUXPart
import aiux.compose.model.AIUXReasoningState
import aiux.compose.model.AIUXRun
import aiux.compose.model.AIUXSnapshot
import aiux.compose.model.AIUXStepItem
import aiux.compose.model.AIUXStepStatus
import aiux.compose.model.AIUXStepsVariant
import aiux.compose.model.AIUXTerminalStatus
import aiux.compose.model.AIUXTestStatus
import aiux.compose.model.AIUXTool
import aiux.elements.model.AIEAttachmentData
import aiux.elements.model.AIEAttachmentState
import aiux.elements.model.AIEChainOfThoughtStepData
import aiux.elements.model.AIEChatData
import aiux.elements.model.AIEChatMessageData
import aiux.elements.model.AIEChatPartData
import aiux.elements.model.AIEChatStatus
import aiux.elements.model.AIEConfirmationState
import aiux.elements.model.AIEFileEntryKind
import aiux.elements.model.AIEFileTreeEntryData
import aiux.elements.model.AIEMessageRole
import aiux.elements.model.AIEPlanStepData
import aiux.elements.model.AIEPromptInputData
import aiux.elements.model.AIEQueueItemData
import aiux.elements.model.AIEQueueItemStatus
import aiux.elements.model.AIESourceData
import aiux.elements.model.AIEStackFrameData
import aiux.elements.model.AIEStepStatus
import aiux.elements.model.AIESubagentCallData
import aiux.elements.model.AIESuggestionItemData
import aiux.elements.model.AIETaskItemData
import aiux.elements.model.AIETaskItemIcon
import aiux.elements.model.AIETerminalStatus
import aiux.elements.model.AIETestCaseData
import aiux.elements.model.AIETestStatus
import aiux.elements.model.AIETestSuiteData
import aiux.elements.model.AIEToolApprovalData
import aiux.elements.model.AIEToolState
import java.net.URLDecoder
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonNull

// Pure mapping from a session snapshot to the element data contract. The rules match the web
// renderer's `mapping.ts`.

/** A protocol part drawn by the protocol renderers instead of an element. */
data class AIUXPassthrough(
    val part: AIUXPart,
    /** The message that holds the part; empty for session activity. */
    val messageId: String,
)

/**
 * [AIEChatData] plus what the element contract cannot carry.
 *
 * Kinds without an element (artifact, status, progress, surface, error, unknown kinds and
 * dangling references) stay in place as [AIEChatPartData.Unsupported] placeholders whose `type`
 * keys into [passthrough]. The element chat view ignores them; `AIConversation` draws them.
 */
data class AIUXChatData(
    val chat: AIEChatData,
    val passthrough: Map<String, AIUXPassthrough> = emptyMap(),
    /** Tools, approvals, artifacts and surfaces outside every message. */
    val activity: List<AIEChatPartData> = emptyList(),
) {
    /** The protocol part behind a placeholder, or null for an element part. */
    fun passthroughFor(part: AIEChatPartData): AIUXPassthrough? =
        (part as? AIEChatPartData.Unsupported)?.let { passthrough[it.type] }
}

/**
 * A session snapshot as chat data. Never mutates the snapshot.
 *
 * @param capabilities merged over the session's capabilities; these win.
 */
fun aiuxChatData(
    snapshot: AIUXSnapshot,
    capabilities: List<AIUXCapability> = emptyList(),
): AIUXChatData {
    val mapper = ChatMapper(snapshot)
    val messages = snapshot.messages.map(mapper::message).toMutableList()

    // On a reply that has finished: a streaming one still needs "Thinking".
    val usage = contextPart(snapshot.runs)
    val reply = messages.indexOfLast {
        it.role == AIEMessageRole.ASSISTANT && it.streaming != true
    }
    if (usage != null && reply >= 0) {
        messages[reply] = messages[reply].copy(parts = messages[reply].parts.orEmpty() + usage)
    }

    val status = when {
        mapper.live -> AIEChatStatus.STREAMING
        snapshot.runs.lastOrNull()?.status == AIRunStatus.Failed -> AIEChatStatus.ERROR
        else -> AIEChatStatus.READY
    }
    val enabled = (snapshot.session?.capabilities.orEmpty() + capabilities)
        .associate { it.id to it.enabled }
    val activity = mapper.activity()

    return AIUXChatData(
        chat = AIEChatData(
            messages = messages,
            input = AIEPromptInputData(status = status, canAttach = enabled["files.upload"] ?: true),
            status = status,
        ),
        passthrough = mapper.passthrough,
        activity = activity,
    )
}

/** Lookups shared by every message of one snapshot, and the passthrough parts they collect. */
private class ChatMapper(private val snapshot: AIUXSnapshot) {
    val passthrough = LinkedHashMap<String, AIUXPassthrough>()

    private val tools = snapshot.toolById
    private val approvals = snapshot.approvalById

    /** Tool and approval rows already placed, so each appears once in the whole snapshot. */
    private val seen = HashSet<String>()

    private val referencedParts = snapshot.messages.flatMap { it.parts }
    private val referencedTools =
        referencedParts.filterIsInstance<AIUXPart.ToolRef>().mapTo(HashSet()) { it.toolId }
    private val referencedApprovals =
        referencedParts.filterIsInstance<AIUXPart.ApprovalRef>().mapTo(HashSet()) { it.approvalId }

    /** Tool id to the approval shown as part of that tool. */
    private val toolApprovals: Map<String, AIUXApproval> = buildMap {
        for (approval in snapshot.approvals) {
            val toolId = approval.toolId ?: continue
            if (toolId !in tools) continue
            // An approval placed in a message without its tool stays where it was put.
            if (toolId !in referencedTools && approval.id in referencedApprovals) continue
            // A pending request wins; otherwise the latest.
            if (get(toolId)?.status != AIApprovalStatus.Requested) put(toolId, approval)
        }
    }

    /** Approvals that a tool shows, so they are not drawn on their own. */
    private val foldedApprovals = toolApprovals.values.mapTo(HashSet()) { it.id }

    /** A run or message is in progress. */
    val live: Boolean =
        !snapshot.activeRunId.isNullOrEmpty() || snapshot.messages.any { it.streaming }

    /** False once the chat has stopped; null when nothing says. */
    private val streaming: Boolean? = when {
        live -> true
        snapshot.runs.lastOrNull()?.status.let { it != null && it != AIRunStatus.Running } -> false
        else -> null
    }

    private fun placeholder(part: AIUXPart, messageId: String): AIEChatPartData {
        val base = "aiux:$messageId/${part.id}"
        var key = base
        var n = 1
        while (key in passthrough) key = "$base#${++n}"
        passthrough[key] = AIUXPassthrough(part, messageId)
        return AIEChatPartData.Unsupported(key)
    }

    fun message(message: AIUXMessage): AIEChatMessageData {
        val parts = mutableListOf<AIEChatPartData>()
        val attachments = mutableListOf<AIEAttachmentData>()
        // Citation ids dropped as duplicates, mapped to the id that stayed.
        val aliases = HashMap<String, String>()
        // Indices of the text parts that came from prose, where citation links live.
        val prose = mutableListOf<Int>()
        // Only the assistant writes markdown; other roles are shown as written.
        val literal = if (message.role == AIRole.Assistant) null else true
        val run = mutableListOf<AIESourceData>()
        var runId = ""
        val stopped = message.status == AIMessageStatus.Cancelled ||
            message.status == AIMessageStatus.Failed

        fun flushSources() {
            if (run.isEmpty()) return
            parts += AIEChatPartData.Sources(runId, run.toList())
            run.clear()
        }

        for (part in message.parts) {
            if (part is AIUXPart.Citation) {
                val source = sourceData(part.citation, part.id)
                if (run.isEmpty()) runId = part.id
                val kept = if (source.url.isEmpty()) null else run.firstOrNull { it.url == source.url }
                if (kept != null) aliases[source.id] = kept.id else run += source
                continue
            }
            flushSources()

            when (part) {
                // A `text` part is never markdown, whoever wrote it.
                is AIUXPart.Text -> parts += AIEChatPartData.Text(part.id, part.text, literal = true)
                is AIUXPart.Markdown -> {
                    if (literal == null) prose += parts.size
                    parts += AIEChatPartData.Text(part.id, part.markdown, literal)
                }
                // Fenced here, so it draws as a code block for every role.
                is AIUXPart.Code -> parts += AIEChatPartData.Text(
                    part.id,
                    fencedCode(part.code, part.language),
                    literal = false,
                )
                is AIUXPart.Image -> attachments += attachmentData(part.attachment, part.id, image = true)
                is AIUXPart.Attachment -> attachments += attachmentData(part.attachment, part.id, image = false)
                is AIUXPart.ToolRef -> {
                    val tool = tools[part.toolId]
                    if (tool == null) {
                        parts += placeholder(part, message.id)
                    } else if (seen.add("tool:${tool.id}")) {
                        parts += toolParts(tool, message.id, stopped)
                    }
                }
                is AIUXPart.ApprovalRef -> {
                    val approval = approvals[part.approvalId]
                    if (approval == null) {
                        parts += placeholder(part, message.id)
                    } else if (approval.id !in foldedApprovals && seen.add("approval:${approval.id}")) {
                        parts += standalonePart(approval)
                    }
                }
                else -> parts += aiuxElementPart(part, streaming) ?: placeholder(part, message.id)
            }
        }
        flushSources()

        val sourceIds = parts.filterIsInstance<AIEChatPartData.Sources>()
            .flatMapTo(HashSet()) { sources -> sources.sources.map { it.id } }
        for (index in prose) {
            val text = parts[index] as AIEChatPartData.Text
            parts[index] = text.copy(text = resolveCitations(text.text, aliases, sourceIds))
        }

        val failedSilently = message.status == AIMessageStatus.Failed &&
            message.parts.none { it is AIUXPart.Error }

        return AIEChatMessageData(
            id = message.id,
            role = when (message.role) {
                AIRole.User -> AIEMessageRole.USER
                AIRole.System -> AIEMessageRole.SYSTEM
                AIRole.Assistant, AIRole.Tool -> AIEMessageRole.ASSISTANT
            },
            parts = if (stopped) parts.map(::settled) else parts,
            streaming = if (message.streaming) true else null,
            attachments = attachments.ifEmpty { null },
            header = when (message.role) {
                AIRole.System -> "System"
                AIRole.Tool -> "Tool"
                else -> null
            },
            footer = if (message.status == AIMessageStatus.Cancelled) "Stopped" else null,
            errorText = if (failedSilently) "Response failed" else null,
        )
    }

    /** An approval that no tool row shows. */
    private fun standalonePart(approval: AIUXApproval): AIEChatPartData {
        val tool = approval.toolId?.let(tools::get)
        // A pending request draws the call, so a tool no message names needs no row of its own.
        if (tool != null && approval.status == AIApprovalStatus.Requested &&
            tool.id !in referencedTools && tool.id !in toolApprovals
        ) {
            seen.add("tool:${tool.id}")
        }
        return aiuxApprovalPart(approval, tool, streaming)
    }

    private fun toolParts(
        tool: AIUXTool,
        messageId: String,
        stopped: Boolean = false,
    ): List<AIEChatPartData> {
        val data = toolData(tool, toolApprovals[tool.id], streaming)
        val state = data.state
        val progress = tool.progress
        if (stopped || progress == null || tool.status != AIToolStatus.Running) return listOf(data)
        if (state == AIEToolState.APPROVAL_REQUESTED || state == AIEToolState.OUTPUT_DENIED) {
            return listOf(data)
        }
        // The tool element has no meter, so progress follows it.
        return listOf(data, placeholder(AIUXPart.Progress("${tool.id}-progress", progress), messageId))
    }

    fun activity(): List<AIEChatPartData> {
        val surfaces = referencedParts.filterIsInstance<AIUXPart.SurfaceRef>().mapTo(HashSet()) { it.surfaceId }
        val artifacts = referencedParts.filterIsInstance<AIUXPart.ArtifactRef>().mapTo(HashSet()) { it.artifactId }
        return buildList {
            snapshot.tools.filter { it.id !in referencedTools && seen.add("tool:${it.id}") }
                .forEach { addAll(toolParts(it, "")) }
            snapshot.approvals
                .filter { it.id !in referencedApprovals && it.id !in foldedApprovals }
                .filter { seen.add("approval:${it.id}") }
                .forEach { add(standalonePart(it)) }
            snapshot.artifacts.filter { it.id !in artifacts }
                .forEach { add(placeholder(AIUXPart.ArtifactRef("activity-artifact-${it.id}", it.id), "")) }
            snapshot.surfaces.filter { it.id !in surfaces }
                .forEach { add(placeholder(AIUXPart.SurfaceRef("activity-surface-${it.id}", it.id), "")) }
        }
    }
}

/**
 * Parts that need nothing but themselves. Null for every other kind, including a `steps`
 * variant this renderer does not know.
 *
 * @param streaming whether the chat is running; only a queue reads it.
 */
fun aiuxElementPart(part: AIUXPart, streaming: Boolean? = null): AIEChatPartData? = when (part) {
    is AIUXPart.Reasoning -> AIEChatPartData.Reasoning(
        id = part.id,
        text = part.text,
        streaming = part.state == AIUXReasoningState.Streaming,
        durationMs = part.durationMs,
    )
    is AIUXPart.Steps -> stepsPart(part, streaming)
    is AIUXPart.Checkpoint -> AIEChatPartData.Checkpoint(part.id, part.label)
    is AIUXPart.Suggestions -> AIEChatPartData.Suggestion(
        part.id,
        part.items.map { AIESuggestionItemData(it.id, it.label, it.prompt) },
    )
    is AIUXPart.FileTree -> AIEChatPartData.FileTree(
        id = part.id,
        entries = part.entries.map {
            AIEFileTreeEntryData(
                it.path,
                if (it.kind == AIUXFileEntryKind.Folder) AIEFileEntryKind.FOLDER else AIEFileEntryKind.FILE,
            )
        },
        selectedPath = part.selectedPath,
    )
    is AIUXPart.StackTrace -> AIEChatPartData.StackTrace(
        id = part.id,
        errorType = part.errorType,
        message = part.message,
        frames = part.frames.map { AIEStackFrameData(it.functionName, it.file, it.line, it.column, it.internal) },
        raw = part.raw,
    )
    is AIUXPart.Terminal -> AIEChatPartData.Terminal(
        id = part.id,
        command = part.command,
        output = part.output,
        status = when (part.status) {
            AIUXTerminalStatus.Running -> AIETerminalStatus.RUNNING
            AIUXTerminalStatus.Done -> AIETerminalStatus.DONE
            AIUXTerminalStatus.Error -> AIETerminalStatus.ERROR
        },
        exitCode = part.exitCode,
    )
    is AIUXPart.TestResults -> AIEChatPartData.TestResults(
        id = part.id,
        suites = part.suites.map { suite ->
            AIETestSuiteData(
                suite.name,
                suite.tests.map {
                    AIETestCaseData(
                        name = it.name,
                        status = when (it.status) {
                            AIUXTestStatus.Passed -> AIETestStatus.PASSED
                            AIUXTestStatus.Failed -> AIETestStatus.FAILED
                            AIUXTestStatus.Skipped -> AIETestStatus.SKIPPED
                            AIUXTestStatus.Running -> AIETestStatus.RUNNING
                        },
                        durationMs = it.durationMs,
                        errorMessage = it.errorMessage,
                        errorStack = it.errorStack,
                    )
                },
            )
        },
        durationMs = part.durationMs,
    )
    else -> null
}

// Steps.

/** Elements draw one level, so nested steps follow their parent. */
private fun flattenSteps(items: List<AIUXStepItem>): List<AIUXStepItem> =
    items.flatMap { listOf(it) + flattenSteps(it.items) }

private fun overallStatus(part: AIUXPart.Steps, items: List<AIUXStepItem>): AIUXStepStatus =
    part.status ?: when {
        items.any { it.status == AIUXStepStatus.Running } -> AIUXStepStatus.Running
        items.any { it.status == AIUXStepStatus.Error } -> AIUXStepStatus.Error
        items.isNotEmpty() && items.all { it.status == AIUXStepStatus.Complete } -> AIUXStepStatus.Complete
        else -> AIUXStepStatus.Pending
    }

private fun AIUXStepStatus.element(): AIEStepStatus = when (this) {
    AIUXStepStatus.Pending -> AIEStepStatus.PENDING
    AIUXStepStatus.Running -> AIEStepStatus.RUNNING
    AIUXStepStatus.Complete -> AIEStepStatus.COMPLETE
    AIUXStepStatus.Error -> AIEStepStatus.ERROR
}

private fun stepsPart(part: AIUXPart.Steps, streaming: Boolean?): AIEChatPartData {
    val items = flattenSteps(part.items)
    val status = overallStatus(part, items)
    val running = status == AIUXStepStatus.Running
    return when (part.variant) {
        AIUXStepsVariant.ChainOfThought -> AIEChatPartData.ChainOfThought(
            id = part.id,
            title = part.title,
            running = running,
            steps = items.map {
                AIEChainOfThoughtStepData(it.id, it.title, it.status.element(), it.detail, it.results)
            },
        )
        AIUXStepsVariant.Plan -> AIEChatPartData.Plan(
            id = part.id,
            title = part.title ?: "Plan",
            description = part.description,
            streaming = running,
            steps = items.map { AIEPlanStepData(it.id, it.title, it.status.element(), it.detail) },
        )
        AIUXStepsVariant.Task -> AIEChatPartData.Task(
            id = part.id,
            title = part.title ?: "Task",
            status = status.element(),
            items = items.map {
                AIETaskItemData(
                    id = it.id,
                    title = it.title,
                    status = it.status.element(),
                    icon = when (it.icon) {
                        "none" -> AIETaskItemIcon.NONE
                        "search" -> AIETaskItemIcon.SEARCH
                        "file" -> AIETaskItemIcon.FILE
                        else -> null
                    },
                    files = it.files,
                )
            },
        )
        AIUXStepsVariant.Queue -> AIEChatPartData.Queue(
            id = part.id,
            streaming = streaming ?: running,
            items = items.map {
                AIEQueueItemData(
                    id = it.id,
                    title = it.title,
                    status = when (it.status) {
                        AIUXStepStatus.Running -> AIEQueueItemStatus.IN_PROGRESS
                        AIUXStepStatus.Complete -> AIEQueueItemStatus.COMPLETED
                        AIUXStepStatus.Pending, AIUXStepStatus.Error -> AIEQueueItemStatus.PENDING
                    },
                    // A queue has no failed state, so the failure is written out.
                    description = if (it.status == AIUXStepStatus.Error) {
                        listOfNotNull("Failed", it.detail?.takeIf(String::isNotEmpty)).joinToString(": ")
                    } else {
                        it.detail
                    },
                )
            },
        )
        AIUXStepsVariant.Subagent -> AIEChatPartData.Subagent(
            id = part.id,
            name = part.title ?: "subagent",
            status = status.element(),
            model = part.model,
            durationMs = part.durationMs,
            task = part.task,
            tools = part.tools,
            calls = items.map { AIESubagentCallData(it.id, it.title, it.status.element()) },
            output = part.output,
        )
    }
}

// Stopped replies.

private fun AIEStepStatus.halted(): AIEStepStatus =
    if (this == AIEStepStatus.RUNNING) AIEStepStatus.PENDING else this

/**
 * A part of a cancelled or failed message, with nothing left spinning: nothing streams, running
 * steps and tasks are pending, a running terminal has failed and running tests are skipped.
 */
private fun settled(part: AIEChatPartData): AIEChatPartData = when (part) {
    is AIEChatPartData.Reasoning -> part.copy(streaming = false)
    is AIEChatPartData.Tool -> part.copy(
        streaming = false,
        // "Approved and running" has no stopped form of its own.
        state = when {
            part.state != AIEToolState.APPROVAL_RESPONDED -> part.state
            part.input == null -> AIEToolState.INPUT_STREAMING
            else -> AIEToolState.INPUT_AVAILABLE
        },
    )
    is AIEChatPartData.Confirmation ->
        if (part.state == AIEConfirmationState.APPROVAL_RESPONDED) {
            part.copy(state = AIEConfirmationState.OUTPUT_AVAILABLE)
        } else {
            part
        }
    is AIEChatPartData.ChainOfThought -> part.copy(
        running = false,
        steps = part.steps.map { it.copy(status = it.status.halted()) },
    )
    is AIEChatPartData.Plan -> part.copy(
        streaming = false,
        steps = part.steps.map { it.copy(status = it.status.halted()) },
    )
    is AIEChatPartData.Task -> part.copy(
        status = part.status.halted(),
        items = part.items.map { it.copy(status = it.status.halted()) },
    )
    is AIEChatPartData.Queue -> part.copy(
        streaming = false,
        items = part.items.map {
            if (it.status == AIEQueueItemStatus.IN_PROGRESS) {
                it.copy(status = AIEQueueItemStatus.PENDING)
            } else {
                it
            }
        },
    )
    is AIEChatPartData.Subagent -> part.copy(
        status = part.status.halted(),
        calls = part.calls?.map { it.copy(status = it.status.halted()) },
    )
    is AIEChatPartData.Terminal ->
        if (part.status == AIETerminalStatus.RUNNING) part.copy(status = AIETerminalStatus.ERROR) else part
    is AIEChatPartData.TestResults -> part.copy(
        suites = part.suites.map { suite ->
            suite.copy(
                tests = suite.tests.map {
                    if (it.status == AIETestStatus.RUNNING) it.copy(status = AIETestStatus.SKIPPED) else it
                },
            )
        },
    )
    else -> part
}

// Tools and approvals.

private fun JsonElement?.present(): JsonElement? = this?.takeIf { it != JsonNull }

private fun toolState(tool: AIUXTool, approval: AIUXApproval?): AIEToolState {
    when (approval?.status) {
        AIApprovalStatus.Requested -> return AIEToolState.APPROVAL_REQUESTED
        AIApprovalStatus.Rejected, AIApprovalStatus.Expired -> return AIEToolState.OUTPUT_DENIED
        AIApprovalStatus.Approved ->
            if (tool.status == AIToolStatus.Running) return AIEToolState.APPROVAL_RESPONDED
        AIApprovalStatus.Executed, null -> Unit
    }
    return when (tool.status) {
        AIToolStatus.Completed -> AIEToolState.OUTPUT_AVAILABLE
        AIToolStatus.Failed -> AIEToolState.OUTPUT_ERROR
        AIToolStatus.Running ->
            if (tool.input.present() != null) AIEToolState.INPUT_AVAILABLE else AIEToolState.INPUT_STREAMING
    }
}

/** Everything the reader needs to see before deciding. */
private fun approvalDescription(approval: AIUXApproval): String? = listOfNotNull(
    approval.description,
    approval.action?.let { "Runs ${it.id} on approval" },
    approval.expiresAt?.takeIf { approval.status == AIApprovalStatus.Requested }?.let { "Expires $it" },
).filter { it.isNotEmpty() }.joinToString(" · ").ifEmpty { null }

private fun toolData(tool: AIUXTool, approval: AIUXApproval?, streaming: Boolean?) = AIEChatPartData.Tool(
    id = tool.id,
    name = tool.name,
    state = toolState(tool, approval),
    input = tool.input.present(),
    output = tool.result.present(),
    errorText = tool.error?.message,
    streaming = streaming,
    approval = approval?.let { AIEToolApprovalData(it.id, it.prompt, approvalDescription(it)) },
)

/**
 * An approval drawn away from its tool's row. [tool] is the call it gates, if any. While it is
 * pending, a known call is drawn with it, so the reader sees its name and input before deciding;
 * everything else is a confirmation.
 */
fun aiuxApprovalPart(
    approval: AIUXApproval,
    tool: AIUXTool? = null,
    streaming: Boolean? = null,
): AIEChatPartData =
    if (tool != null && approval.status == AIApprovalStatus.Requested) {
        // The tool may have a row of its own, so the id names the approval too.
        toolData(tool, approval, streaming).copy(id = "${tool.id}:${approval.id}")
    } else {
        aiuxConfirmationPart(approval, tool)
    }

/** An approval drawn as a confirmation. [tool] is the call it gates, if any. */
fun aiuxConfirmationPart(approval: AIUXApproval, tool: AIUXTool? = null): AIEChatPartData.Confirmation {
    val status = approval.status
    return AIEChatPartData.Confirmation(
        id = approval.id,
        title = approval.prompt,
        description = approvalDescription(approval),
        state = when {
            status == AIApprovalStatus.Requested -> AIEConfirmationState.APPROVAL_REQUESTED
            status == AIApprovalStatus.Rejected || status == AIApprovalStatus.Expired ->
                AIEConfirmationState.OUTPUT_DENIED
            status == AIApprovalStatus.Approved && tool?.status == AIToolStatus.Running ->
                AIEConfirmationState.APPROVAL_RESPONDED
            else -> AIEConfirmationState.OUTPUT_AVAILABLE
        },
        approved = if (status == AIApprovalStatus.Requested) {
            null
        } else {
            status == AIApprovalStatus.Approved || status == AIApprovalStatus.Executed
        },
        resolvedLabel = if (status == AIApprovalStatus.Expired) "Expired" else null,
        // With no tool, the action's payload is the only thing that shows what runs.
        input = if (tool == null) approval.action?.payload?.takeIf { it.isNotEmpty() } else null,
    )
}

// Citations, attachments and code.

// URL allowlists for agent-supplied data (docs/PLAN.md §23). `aiux:` is the protocol's own
// host-mediated scheme; everything script-capable drops.
private val SafeUrl = Regex("^(aiux:|https?:|mailto:|tel:|#|/|\\./|\\.\\./)", RegexOption.IGNORE_CASE)
private val SafeImage = Regex("^(aiux:|data:image/|https?:|#|/|\\./|\\.\\./)", RegexOption.IGNORE_CASE)

private fun allowedUrl(url: String, allowed: Regex): String =
    url.trim().takeIf { allowed.containsMatchIn(it) }.orEmpty()

private fun sourceData(citation: AIUXCitation, partId: String): AIESourceData {
    val url = citation.uri?.let { allowedUrl(it, SafeUrl) }.orEmpty()
    return AIESourceData(
        id = citation.id ?: partId,
        url = url,
        // Without a link there is no host name to fall back to.
        title = citation.title ?: if (url.isEmpty()) citation.source ?: "Source" else null,
        quote = citation.snippet,
    )
}

private fun attachmentData(attachment: AIUXAttachment, partId: String, image: Boolean): AIEAttachmentData {
    val mediaType = attachment.mimeType ?: if (image) "image/*" else null
    val allowed = if (mediaType?.startsWith("image/") == true) SafeImage else SafeUrl
    return AIEAttachmentData(
        id = attachment.id ?: partId,
        name = attachment.name ?: if (image) "Image" else "Attachment",
        mediaType = mediaType,
        url = attachment.uri?.let { allowedUrl(it, allowed) }?.ifEmpty { null },
        sizeBytes = attachment.sizeBytes,
        state = when (attachment.state) {
            AIUXAttachmentState.Idle -> AIEAttachmentState.IDLE
            AIUXAttachmentState.Uploading -> AIEAttachmentState.UPLOADING
            AIUXAttachmentState.Processing -> AIEAttachmentState.PROCESSING
            AIUXAttachmentState.Error -> AIEAttachmentState.ERROR
            AIUXAttachmentState.Done -> AIEAttachmentState.DONE
            null -> null
        },
        progress = attachment.progress,
        errorText = attachment.errorText,
    )
}

private val Backticks = Regex("`+")
private val FenceInfoNoise = Regex("[`\\s]")

private fun fencedCode(code: String, language: String?): String {
    val longest = Backticks.findAll(code).maxOfOrNull { it.value.length } ?: 0
    val fence = "`".repeat(maxOf(3, longest + 1))
    val info = language.orEmpty().replace(FenceInfoNoise, "")
    return "$fence$info\n${code.removeSuffix("\n")}\n$fence"
}

private val CiteLink = Regex("(]\\(\\s*<?aiux-cite:)([^)\\s>]+)")
private val UnsafeInLink = Regex("[\\s()<>]")

/**
 * Points `aiux-cite:` links at the source that stayed. The element reads the id as written, so a
 * percent-encoded id is rewritten to the source's own id.
 */
private fun resolveCitations(text: String, aliases: Map<String, String>, sourceIds: Set<String>): String {
    // Nothing to point at means nothing to rewrite, so a streaming message skips the regex.
    if (aliases.isEmpty() && sourceIds.isEmpty()) return text
    return CiteLink.replace(text) { match ->
        val (prefix, raw) = match.destructured
        val decoded = percentDecode(raw)
        val target = aliases[raw] ?: aliases[decoded] ?: decoded.takeIf { raw !in sourceIds && it in sourceIds }
        if (target == null || UnsafeInLink.containsMatchIn(target)) match.value else prefix + target
    }
}

private fun percentDecode(value: String): String = try {
    URLDecoder.decode(value.replace("+", "%2B"), "UTF-8")
} catch (_: IllegalArgumentException) {
    value
}

// Context.

/** Context-window usage of the latest run that reports it. */
private fun contextPart(runs: List<AIUXRun>): AIEChatPartData.Context? {
    val run = runs.lastOrNull { it.usage != null } ?: return null
    val usage = run.usage ?: return null
    // Without a window size there is no percentage to show.
    val max = usage.maxTokens?.takeIf { it > 0 } ?: return null
    return AIEChatPartData.Context(
        id = "context-${run.id}",
        usedTokens = usage.totalTokens ?: ((usage.inputTokens ?: 0) + (usage.outputTokens ?: 0)),
        maxTokens = max,
        inputTokens = usage.inputTokens,
        outputTokens = usage.outputTokens,
        reasoningTokens = usage.reasoningTokens,
        cachedTokens = usage.cachedTokens,
        costUsd = usage.costUsd,
        modelId = usage.modelId,
    )
}
