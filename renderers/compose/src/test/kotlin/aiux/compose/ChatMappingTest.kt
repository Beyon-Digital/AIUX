package aiux.compose

import aiux.AiuxSession
import aiux.compose.components.aiuxComposerSendAction
import aiux.compose.components.fromPart
import aiux.compose.mapping.AIUXChatData
import aiux.compose.mapping.aiuxChatData
import aiux.compose.mapping.aiuxChatLayout
import aiux.compose.mapping.partGroups
import aiux.compose.AIUXMotion
import aiux.compose.toAIEMotion
import aiux.compose.model.AIUXAction
import aiux.compose.model.AIUXCapability
import aiux.compose.model.AIUXModelParser
import aiux.compose.model.AIUXPart
import aiux.compose.model.AIUXSnapshot
import aiux.elements.model.AIEAttachmentState
import aiux.elements.model.AIEChatPartData
import aiux.elements.model.AIEChatStatus
import aiux.elements.model.AIEConfirmationState
import aiux.elements.model.AIEFileEntryKind
import aiux.elements.model.AIEMessageRole
import aiux.elements.model.AIEQueueItemStatus
import aiux.elements.model.AIEStepStatus
import aiux.elements.model.AIETaskItemIcon
import aiux.elements.model.AIETerminalStatus
import aiux.elements.model.AIETestStatus
import aiux.elements.model.AIEToolState
import aiux.elements.theme.AIEMotionSettings
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertIs
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive

/** Snapshot to element data, one rule per protocol part kind. */
class ChatMappingTest {

    private fun snapshot(body: String): AIUXSnapshot =
        AIUXModelParser.parseSnapshot("""{"protocolVersion":"0.2","sessionId":"s1",$body}""")

    private fun message(parts: String, extra: String = "", role: String = "assistant", status: String = "complete") =
        """"messages":[{"id":"m1","role":"$role","status":"$status","parts":[$parts]}]$extra"""

    private fun map(parts: String, extra: String = "", status: String = "complete") =
        aiuxChatData(snapshot(message(parts, extra, status = status)))

    private fun AIUXChatData.parts(): List<AIEChatPartData> = chat.messages.single().parts.orEmpty()

    private inline fun <reified T : AIEChatPartData> List<AIEChatPartData>.one(): T =
        filterIsInstance<T>().single()

    private inline fun <reified T : AIEChatPartData> only(parts: String, extra: String = ""): T =
        assertIs<T>(map(parts, extra).parts().single())

    private fun fixture(name: String): AIUXSnapshot =
        AiuxSession.create("""{"sessionId":"s1"}""").use { session ->
            session.dispatchBatch(FixtureHarness.load(name).eventsJsonArray)
            AIUXModelParser.parseSnapshot(session.snapshot())
        }

    @Test
    fun textMarkdownAndCodeBecomeTextParts() {
        val data = map(
            """{"id":"a","type":"text","text":"hi"},
               {"id":"b","type":"markdown","markdown":"**b**"},
               {"id":"c","type":"code","language":"k t","code":"val x = \"```\"\n"}""",
        )
        assertEquals(
            listOf("hi", "**b**", "````kt\nval x = \"```\"\n````"),
            data.parts().map { assertIs<AIEChatPartData.Text>(it).text },
        )
    }

    @Test
    fun imageAndAttachmentBecomeMessageAttachments() {
        val data = map(
            """{"id":"a","type":"image","attachment":{"uri":"data:image/png;base64,AA=="}},
               {"id":"b","type":"attachment","attachment":{"id":"f1","name":"x.pdf","mimeType":"application/pdf",
                 "uri":"javascript:alert(1)","sizeBytes":9,"state":"uploading","progress":0.25,"errorText":"slow"}}""",
        )
        assertTrue(data.parts().isEmpty())
        val (image, file) = data.chat.messages.single().attachments!!
        assertEquals("a", image.id)
        assertEquals("Image", image.name)
        assertEquals("image/*", image.mediaType)
        assertEquals("data:image/png;base64,AA==", image.url)
        assertEquals("f1", file.id)
        assertNull(file.url)
        assertEquals(AIEAttachmentState.UPLOADING, file.state)
        assertEquals(0.25, file.progress)
        assertEquals("slow", file.errorText)
    }

    @Test
    fun attachmentUploadFixtureKeepsStates() {
        val attachments = aiuxChatData(fixture("attachment-upload")).chat.messages.single().attachments!!
        assertEquals(
            listOf(
                AIEAttachmentState.IDLE, AIEAttachmentState.DONE, AIEAttachmentState.PROCESSING,
                AIEAttachmentState.ERROR, AIEAttachmentState.UPLOADING,
            ),
            attachments.map { it.state },
        )
    }

    @Test
    fun consecutiveCitationsShareOneSourcesPartAndResolveLinks() {
        val data = map(
            """{"id":"t","type":"markdown","markdown":"A [1](aiux-cite:c1) B [2](aiux-cite:c%202) C [3](aiux-cite:p4)"},
               {"id":"p1","type":"citation","citation":{"id":"c1","uri":"https://a.dev","snippet":"q"}},
               {"id":"p2","type":"citation","citation":{"id":"c 2","uri":"https://a.dev"}},
               {"id":"p3","type":"citation","citation":{"source":"index"}},
               {"id":"p4","type":"citation","citation":{"uri":"https://a.dev"}},
               {"id":"s","type":"status","text":"ok"},
               {"id":"p5","type":"citation","citation":{"id":"c5","uri":"https://a.dev"}}""",
        )
        val sources = data.parts().filterIsInstance<AIEChatPartData.Sources>()
        assertEquals(listOf("p1", "p5"), sources.map { it.id })
        assertEquals(listOf("c1", "p3"), sources[0].sources.map { it.id })
        assertEquals("q", sources[0].sources[0].quote)
        assertNull(sources[0].sources[0].title)
        assertEquals("index", sources[0].sources[1].title)
        assertEquals("", sources[0].sources[1].url)
        assertEquals(
            "A [1](aiux-cite:c1) B [2](aiux-cite:c1) C [3](aiux-cite:c1)",
            assertIs<AIEChatPartData.Text>(data.parts().first()).text,
        )
    }

    @Test
    fun toolStateFollowsApprovalAndStatus() {
        fun state(status: String, approval: String? = null, input: String? = null): AIEToolState {
            val tool = """{"id":"t1","name":"run","status":"$status"${input?.let { ",\"input\":$it" } ?: ""}}"""
            val approvals = approval?.let { ""","approvals":[{"id":"a1","prompt":"Go?","toolId":"t1","status":"$it"}]""" } ?: ""
            return only<AIEChatPartData.Tool>(
                """{"id":"p","type":"tool","toolId":"t1"}""",
                ""","tools":[$tool]$approvals""",
            ).state
        }
        assertEquals(AIEToolState.APPROVAL_REQUESTED, state("running", "requested"))
        assertEquals(AIEToolState.OUTPUT_DENIED, state("running", "rejected"))
        assertEquals(AIEToolState.OUTPUT_DENIED, state("failed", "expired"))
        assertEquals(AIEToolState.APPROVAL_RESPONDED, state("running", "approved"))
        assertEquals(AIEToolState.OUTPUT_AVAILABLE, state("completed", "approved"))
        assertEquals(AIEToolState.OUTPUT_ERROR, state("failed", "executed"))
        assertEquals(AIEToolState.INPUT_AVAILABLE, state("running", input = """{"q":1}"""))
        assertEquals(AIEToolState.INPUT_STREAMING, state("running", input = "null"))
        assertEquals(AIEToolState.INPUT_STREAMING, state("running"))
    }

    @Test
    fun toolCarriesOutputApprovalAndProgress() {
        val data = map(
            """{"id":"p","type":"tool","toolId":"t1"},{"id":"q","type":"approval","approvalId":"a1"},
               {"id":"again","type":"tool","toolId":"t1"}""",
            ""","tools":[{"id":"t1","name":"run","status":"running","input":{"q":1},"progress":{"current":1,"total":2}}],
               "approvals":[{"id":"a1","prompt":"Go?","description":"Why","toolId":"t1","status":"approved","action":{"id":"git.push"}}]""",
        )
        // The approval folds into the tool, the repeat is dropped and progress follows.
        assertEquals(2, data.parts().size)
        val tool = assertIs<AIEChatPartData.Tool>(data.parts()[0])
        assertEquals("Go?", tool.approval?.title)
        assertEquals("Why · Runs git.push on approval", tool.approval?.description)
        val progress = assertNotNull(data.passthroughFor(data.parts()[1]))
        assertEquals("t1-progress", assertIs<AIUXPart.Progress>(progress.part).id)

        val failed = only<AIEChatPartData.Tool>(
            """{"id":"p","type":"tool","toolId":"t1"}""",
            ""","tools":[{"id":"t1","name":"run","status":"failed","error":{"code":"x","message":"boom"}}]""",
        )
        assertEquals("boom", failed.errorText)
    }

    @Test
    fun standaloneApprovalBecomesConfirmation() {
        fun confirmation(status: String) = only<AIEChatPartData.Confirmation>(
            """{"id":"p","type":"approval","approvalId":"a1"}""",
            ""","approvals":[{"id":"a1","prompt":"Go?","status":"$status","expiresAt":"2026-01-01T00:00:00Z"}]""",
        )
        val requested = confirmation("requested")
        assertEquals("a1", requested.id)
        assertEquals(AIEConfirmationState.APPROVAL_REQUESTED, requested.state)
        assertNull(requested.approved)
        assertEquals("Expires 2026-01-01T00:00:00Z", requested.description)
        assertEquals(AIEConfirmationState.OUTPUT_DENIED, confirmation("rejected").state)
        assertEquals(AIEConfirmationState.OUTPUT_DENIED, confirmation("expired").state)
        assertEquals("Expired", confirmation("expired").resolvedLabel)
        assertNull(confirmation("rejected").resolvedLabel)
        assertEquals(AIEConfirmationState.OUTPUT_AVAILABLE, confirmation("approved").state)
        assertEquals(true, confirmation("executed").approved)
    }

    @Test
    fun anApprovalWithoutToolShowsItsActionPayloadAsInput() {
        fun confirmation(payload: String) = only<AIEChatPartData.Confirmation>(
            """{"id":"p","type":"approval","approvalId":"a1"}""",
            ""","approvals":[{"id":"a1","prompt":"Delete?","status":"requested",""" +
                """"action":{"id":"fs.delete","payload":$payload}}]""",
        )
        val withPayload = confirmation("""{"path":"/tmp/cache"}""")
        assertEquals(JsonObject(mapOf("path" to JsonPrimitive("/tmp/cache"))), withPayload.input)
        assertNull(withPayload.toolName)
        assertNull(confirmation("{}").input)
    }

    @Test
    fun aPendingApprovalAwayFromItsToolNamesItAndShowsItsInput() {
        val extra = ""","tools":[{"id":"t1","name":"run","status":"running","input":{"cmd":"rm -rf dist"}}],
            "approvals":[{"id":"a1","prompt":"Go?","description":"Why","toolId":"t1","status":"requested"}]"""
        val data = map("""{"id":"p","type":"approval","approvalId":"a1"}""", extra)
        val call = assertIs<AIEChatPartData.Tool>(data.parts().single())
        assertEquals("t1:a1", call.id)
        assertEquals("run", call.name)
        assertEquals(AIEToolState.APPROVAL_REQUESTED, call.state)
        assertEquals("rm -rf dist", call.input!!.jsonObject.getValue("cmd").jsonPrimitive.content)
        assertEquals("a1", call.approval?.id)
        assertEquals("Why", call.approval?.description)
        // The request stands in for the call, so it gets no second row.
        assertTrue(data.activity.isEmpty())
    }

    @Test
    fun aSecondPendingApprovalAlsoNamesItsToolAndHidesNeither() {
        val data = map(
            """{"id":"p","type":"tool","toolId":"t1"},{"id":"q","type":"approval","approvalId":"a2"}""",
            ""","tools":[{"id":"t1","name":"run","status":"running","input":{"q":1}}],
                "approvals":[{"id":"a1","prompt":"One?","toolId":"t1","status":"requested"},
                  {"id":"a2","prompt":"Two?","toolId":"t1","status":"requested"}]""",
        )
        val calls = data.parts().map { assertIs<AIEChatPartData.Tool>(it) }
        assertEquals(listOf("a1", "a2"), calls.map { it.approval?.id })
        assertEquals(listOf("run", "run"), calls.map { it.name })
        assertTrue(calls.all { it.input != null })
        assertEquals(2, calls.map { it.id }.distinct().size)

        val loose = aiuxChatData(
            snapshot(
                """"tools":[{"id":"t1","name":"run","status":"running"}],
                    "approvals":[{"id":"a1","prompt":"One?","toolId":"t1","status":"requested"},
                      {"id":"a2","prompt":"Two?","toolId":"t1","status":"requested"}]""",
            ),
        )
        assertEquals(
            listOf("a1", "a2"),
            loose.activity.map { assertIs<AIEChatPartData.Tool>(it).approval?.id },
        )
    }

    @Test
    fun toolAndApprovalRowsAppearOnceInTheWholeSnapshot() {
        val data = aiuxChatData(
            snapshot(
                """"messages":[
                      {"id":"m1","role":"assistant","status":"complete","parts":[
                        {"id":"a","type":"tool","toolId":"t1"},{"id":"b","type":"approval","approvalId":"a1"}]},
                      {"id":"m2","role":"assistant","status":"complete","parts":[
                        {"id":"c","type":"tool","toolId":"t1"},{"id":"d","type":"approval","approvalId":"a1"},
                        {"id":"e","type":"approval","approvalId":"a2"}]}],
                    "tools":[{"id":"t1","name":"run","status":"completed"},
                      {"id":"t2","name":"loose","status":"completed"},{"id":"t2","name":"loose","status":"completed"}],
                    "approvals":[{"id":"a1","prompt":"One?","status":"approved"},
                      {"id":"a2","prompt":"Two?","toolId":"t1","status":"approved"},
                      {"id":"a3","prompt":"Three?","status":"requested"},
                      {"id":"a3","prompt":"Three?","status":"requested"}]""",
            ),
        )
        val (first, second) = data.chat.messages.map { it.parts.orEmpty() }
        assertEquals(2, first.size)
        assertTrue(second.isEmpty())
        assertEquals(2, data.activity.size)
        assertEquals("t2", assertIs<AIEChatPartData.Tool>(data.activity[0]).id)
        assertEquals("a3", assertIs<AIEChatPartData.Confirmation>(data.activity[1]).id)
    }

    @Test
    fun onlyAssistantMarkdownIsMarkdown() {
        val parts = """{"id":"a","type":"text","text":"**a**"},{"id":"b","type":"markdown","markdown":"**b**"},
            {"id":"c","type":"code","code":"c"}"""
        fun literal(role: String) = aiuxChatData(snapshot(message(parts, role = role)))
            .parts().map { assertIs<AIEChatPartData.Text>(it).literal }
        assertEquals(listOf(true, null, false), literal("assistant"))
        listOf("user", "system", "tool").forEach { assertEquals(listOf(true, true, false), literal(it), it) }
    }

    @Test
    fun fractionalNumbersInASnapshotAreRounded() {
        val reasoning = only<AIEChatPartData.Reasoning>(
            """{"id":"r","type":"reasoning","text":"hm","state":"done","durationMs":1200.5}""",
        )
        assertEquals(1201, reasoning.durationMs)
    }

    @Test
    fun passthroughAndElementActionsNameTheirPart() {
        val retry = AIUXAction("aiux.error.retry", JsonObject(mapOf("messageId" to JsonPrimitive("m1"))))
        assertEquals(
            mapOf("messageId" to JsonPrimitive("m1"), "partId" to JsonPrimitive("p")),
            retry.fromPart("m1", "p").payload.toMap(),
        )
        // Activity belongs to no message.
        assertEquals(retry, retry.fromPart("", "p"))
    }

    @Test
    fun reasoningStateBecomesStreaming() {
        fun reasoning(state: String) = only<AIEChatPartData.Reasoning>(
            """{"id":"r","type":"reasoning","text":"hm","state":"$state","durationMs":1200}""",
        )
        assertEquals(true, reasoning("streaming").streaming)
        assertEquals(false, reasoning("done").streaming)
        assertEquals(1200, reasoning("done").durationMs)
    }

    @Test
    fun stepsVariantsMapToTheirElements() {
        val parts = aiuxChatData(fixture("steps-variants")).chat.messages.single().parts!!
        val chain = assertIs<AIEChatPartData.ChainOfThought>(parts[0])
        assertEquals(false, chain.running)
        assertEquals(listOf("docs.rs", "crates.io"), chain.steps.single().results)
        val plan = assertIs<AIEChatPartData.Plan>(parts[1])
        assertEquals("Ship the release", plan.title)
        assertEquals("Three stages", plan.description)
        assertEquals(2, plan.steps.size)
        val task = assertIs<AIEChatPartData.Task>(parts[2])
        assertEquals(AIEStepStatus.ERROR, task.status)
        assertEquals(AIETaskItemIcon.SEARCH, task.items[0].icon)
        assertEquals(listOf("src/lib.rs", "src/parse.rs"), task.items[0].files)
        val queue = assertIs<AIEChatPartData.Queue>(parts[3])
        assertEquals(false, queue.streaming)
        assertEquals(
            listOf(AIEQueueItemStatus.COMPLETED, AIEQueueItemStatus.PENDING),
            queue.items.map { it.status },
        )
        val subagent = assertIs<AIEChatPartData.Subagent>(parts[4])
        assertEquals("Researcher", subagent.name)
        assertEquals(listOf("Search", "Fetch result"), subagent.calls?.map { it.title })
        assertEquals(5100, subagent.durationMs)
        assertEquals("Two candidates found.", subagent.output)
    }

    @Test
    fun queueRunningFailedAndDefaults() {
        val queue = only<AIEChatPartData.Queue>(
            """{"id":"q","type":"steps","variant":"queue","items":[
                 {"id":"1","title":"a","status":"running"},{"id":"2","title":"b","status":"error","detail":"no"}]}""",
        )
        assertEquals(AIEQueueItemStatus.IN_PROGRESS, queue.items[0].status)
        assertEquals(AIEQueueItemStatus.PENDING, queue.items[1].status)
        assertEquals("Failed: no", queue.items[1].description)
        assertEquals(true, queue.streaming)
        val subagent = only<AIEChatPartData.Subagent>("""{"id":"s","type":"steps","variant":"subagent","items":[]}""")
        assertEquals("subagent", subagent.name)
        assertEquals(AIEStepStatus.PENDING, subagent.status)
    }

    @Test
    fun checkpointAndSuggestions() {
        val data = aiuxChatData(fixture("checkpoint-suggestions"))
        val parts = data.chat.messages.flatMap { it.parts.orEmpty() }
        assertTrue(parts.any { it is AIEChatPartData.Checkpoint })
        val suggestion = parts.filterIsInstance<AIEChatPartData.Suggestion>().single()
        assertTrue(suggestion.suggestions.isNotEmpty())

        val mapped = map(
            """{"id":"c","type":"checkpoint","label":"Saved"},
               {"id":"s","type":"suggestions","items":[{"id":"1","label":"More","prompt":"Tell me more"}]}""",
        )
        assertEquals("Saved", assertIs<AIEChatPartData.Checkpoint>(mapped.parts()[0]).label)
        assertEquals("Tell me more", aiuxChatLayout(mapped).suggestions.single().prompt)
    }

    @Test
    fun fileTreeStackTraceTerminalAndTestResults() {
        val tree = only<AIEChatPartData.FileTree>(
            """{"id":"f","type":"fileTree","selectedPath":"a/b","entries":[
                 {"path":"a","kind":"folder"},{"path":"a/b","kind":"file"}]}""",
        )
        assertEquals(listOf(AIEFileEntryKind.FOLDER, AIEFileEntryKind.FILE), tree.entries.map { it.kind })
        assertEquals("a/b", tree.selectedPath)

        val trace = only<AIEChatPartData.StackTrace>(
            """{"id":"s","type":"stackTrace","errorType":"E","message":"m","raw":"r",
                 "frames":[{"file":"x.rs","line":3,"column":4,"internal":true}]}""",
        )
        assertEquals("E", trace.errorType)
        assertEquals(3, trace.frames.single().line)
        assertEquals(true, trace.frames.single().internal)

        val terminal = only<AIEChatPartData.Terminal>(
            """{"id":"t","type":"terminal","command":"ls","output":"x","status":"error","exitCode":2}""",
        )
        assertEquals(AIETerminalStatus.ERROR, terminal.status)
        assertEquals(2, terminal.exitCode)

        val tests = only<AIEChatPartData.TestResults>(
            """{"id":"r","type":"testResults","durationMs":9,"suites":[{"name":"s","tests":[
                 {"name":"t","status":"failed","errorMessage":"bad"}]}]}""",
        )
        assertEquals(AIETestStatus.FAILED, tests.suites.single().tests.single().status)
        assertEquals("bad", tests.suites.single().tests.single().errorMessage)
    }

    @Test
    fun protocolOnlyKindsStayInPlaceAsPassthrough() {
        val data = map(
            """{"id":"1","type":"artifact","artifactId":"x"},
               {"id":"2","type":"status","text":"ok"},
               {"id":"3","type":"progress","progress":{"current":1}},
               {"id":"4","type":"surface","surfaceId":"x"},
               {"id":"5","type":"error","error":{"code":"c","message":"m"}},
               {"id":"6","type":"hologram"},
               {"id":"7","type":"steps","variant":"kanban","items":[]},
               {"id":"8","type":"tool","toolId":"gone"},
               {"id":"9","type":"approval","approvalId":"gone"}""",
            status = "failed",
        )
        assertEquals(
            (1..9).map { "$it" },
            data.parts().map { assertNotNull(data.passthroughFor(it)).part.id },
        )
        assertTrue(data.parts().all { data.passthroughFor(it)?.messageId == "m1" })
        // An error part already says what failed.
        assertNull(data.chat.messages.single().errorText)
        assertEquals(9, data.partGroups(data.parts()).size)
    }

    @Test
    fun messageStatusAndRoles() {
        val data = aiuxChatData(
            snapshot(
                """"messages":[{"id":"a","role":"system","status":"failed"},
                    {"id":"b","role":"tool","status":"cancelled"}]""",
            ),
        )
        val (system, tool) = data.chat.messages
        assertEquals(AIEMessageRole.SYSTEM, system.role)
        assertEquals("System", system.header)
        assertEquals("Response failed", system.errorText)
        assertEquals(AIEMessageRole.ASSISTANT, tool.role)
        assertEquals("Tool", tool.header)
        assertEquals("Stopped", tool.footer)
    }

    @Test
    fun contextComesFromTheLatestRunUsage() {
        val data = aiuxChatData(
            snapshot(
                message(
                    """{"id":"t","type":"text","text":"done"}""",
                    ""","runs":[{"id":"r1","status":"completed","usage":{"maxTokens":10,"totalTokens":1}},
                        {"id":"r2","status":"completed","usage":{"inputTokens":3,"outputTokens":4,"maxTokens":100,"costUsd":0.5}},
                        {"id":"r3","status":"failed"}]""",
                ),
            ),
        )
        val context = assertIs<AIEChatPartData.Context>(data.parts().last())
        assertEquals("context-r2", context.id)
        assertEquals(7, context.usedTokens)
        assertEquals(0.5, context.costUsd)
        assertEquals(AIEChatStatus.ERROR, data.chat.status)
        assertEquals(1540, fixture("run-usage").runs.single().usage?.totalTokens)
    }

    @Test
    fun unreferencedEntitiesBecomeActivityAndCapabilitiesGateAttach() {
        val snapshot = snapshot(
            """"session":{"id":"s1","capabilities":[{"id":"files.upload","enabled":false}]},
               "tools":[{"id":"t1","name":"run","status":"completed"}],
               "approvals":[{"id":"a1","prompt":"Go?","status":"requested"}],
               "artifacts":[{"id":"x","kind":"code"}],
               "surfaces":[{"id":"sf","root":{"type":"surface","children":[]}}],
               "activeRunId":"r1"""",
        )
        val data = aiuxChatData(snapshot)
        assertIs<AIEChatPartData.Tool>(data.activity[0])
        assertIs<AIEChatPartData.Confirmation>(data.activity[1])
        assertEquals(
            listOf("activity-artifact-x", "activity-surface-sf"),
            data.activity.drop(2).map { data.passthroughFor(it)!!.part.id },
        )
        assertEquals(AIEChatStatus.STREAMING, data.chat.status)
        assertEquals(false, data.chat.input?.canAttach)
        val overridden = aiuxChatData(snapshot, listOf(AIUXCapability("files.upload")))
        assertEquals(true, overridden.chat.input?.canAttach)
        // Activity stands in for the "Thinking" row.
        assertFalse(aiuxChatLayout(data).rows.any { it.thinking })
    }

    @Test
    fun layoutShowsThinkingEmptyAndAnchors() {
        assertTrue(aiuxChatLayout(aiuxChatData(AIUXSnapshot.EMPTY)).rows.isEmpty())

        val sent = aiuxChatLayout(
            aiuxChatData(
                snapshot(message("""{"id":"t","type":"text","text":"q"}""", ""","activeRunId":"r1"""", role = "user")),
            ),
        )
        assertEquals(listOf(true, false), sent.rows.map { it.anchor })
        assertTrue(sent.rows.last().thinking)

        val waiting = aiuxChatLayout(map("", status = "streaming"))
        assertTrue(waiting.rows.single().thinking)
        // A passthrough part is something to look at.
        val busy = aiuxChatLayout(map("""{"id":"s","type":"status","text":"ok"}""", status = "streaming"))
        assertFalse(busy.rows.single().thinking)
    }

    @Test
    fun everyFixtureMapsWithUniqueRowKeys() {
        FixtureHarness.fixtureNames().forEach { name ->
            val data = aiuxChatData(fixture(name))
            val keys = aiuxChatLayout(data).rows.map { it.key }
            assertEquals(keys.distinct(), keys, name)
            (data.chat.messages.flatMap { it.parts.orEmpty() } + data.activity)
                .filterIsInstance<AIEChatPartData.Unsupported>()
                .forEach { assertNotNull(data.passthroughFor(it), name) }
        }
    }

    @Test
    fun themeRolesDriveTheElementPalette() {
        listOf(AIUXTheme.light(), AIUXTheme.dark()).forEach { theme ->
            val palette = theme.toAIEPalette()
            assertEquals(theme.colors.background, palette.background)
            assertEquals(theme.colors.accent, palette.primary)
            assertEquals(theme.colors.accentForeground, palette.primaryForeground)
            assertEquals(theme.colors.destructive, palette.destructive)
        }
    }

    @Test
    fun stoppedRepliesKeepNothingSpinning() {
        val running = """"items":[{"id":"a","title":"A","status":"running"}]"""
        val list = """{"id":"r","type":"reasoning","state":"streaming","text":"Hmm"},
            {"id":"cot","type":"steps","variant":"chainOfThought","status":"running",$running},
            {"id":"plan","type":"steps","variant":"plan",$running},
            {"id":"task","type":"steps","variant":"task","status":"running",$running},
            {"id":"queue","type":"steps","variant":"queue",$running},
            {"id":"sub","type":"steps","variant":"subagent","status":"running",$running},
            {"id":"term","type":"terminal","command":"ls","output":"","status":"running"},
            {"id":"tests","type":"testResults","suites":[{"name":"s","tests":[{"name":"t","status":"running"}]}]},
            {"id":"p","type":"tool","toolId":"t1"}"""
        // Another reply is already running.
        val extra = ""","activeRunId":"r2","tools":[{"id":"t1","name":"run","status":"running",
            "input":{"q":1},"progress":{"current":1,"total":2}}],
            "approvals":[{"id":"a1","prompt":"Go?","toolId":"t1","status":"approved"}]"""
        listOf("cancelled", "failed").forEach { status ->
            val data = map(list, extra, status = status)
            val parts = data.parts()
            assertEquals(false, parts.one<AIEChatPartData.Reasoning>().streaming)
            assertEquals(false, parts.one<AIEChatPartData.ChainOfThought>().running)
            assertEquals(AIEStepStatus.PENDING, parts.one<AIEChatPartData.ChainOfThought>().steps.single().status)
            assertEquals(false, parts.one<AIEChatPartData.Plan>().streaming)
            assertEquals(AIEStepStatus.PENDING, parts.one<AIEChatPartData.Plan>().steps.single().status)
            assertEquals(AIEStepStatus.PENDING, parts.one<AIEChatPartData.Task>().status)
            assertEquals(AIEStepStatus.PENDING, parts.one<AIEChatPartData.Task>().items.single().status)
            assertEquals(false, parts.one<AIEChatPartData.Queue>().streaming)
            assertEquals(AIEQueueItemStatus.PENDING, parts.one<AIEChatPartData.Queue>().items.single().status)
            assertEquals(AIEStepStatus.PENDING, parts.one<AIEChatPartData.Subagent>().status)
            assertEquals(AIEStepStatus.PENDING, parts.one<AIEChatPartData.Subagent>().calls?.single()?.status)
            assertEquals(AIETerminalStatus.ERROR, parts.one<AIEChatPartData.Terminal>().status)
            assertEquals(AIETestStatus.SKIPPED, parts.one<AIEChatPartData.TestResults>().suites.single().tests.single().status)
            assertEquals(AIEToolState.INPUT_AVAILABLE, parts.one<AIEChatPartData.Tool>().state)
            assertEquals(false, parts.one<AIEChatPartData.Tool>().streaming)
            // No meter follows the stopped call.
            assertTrue(data.passthrough.isEmpty())
        }
    }

    @Test
    fun themeMotionDrivesTheElementMotion() {
        assertEquals(AIEMotionSettings.Default, AIUXTheme.light().toAIEMotion())
        assertEquals(
            AIEMotionSettings.None,
            AIUXTheme.dark().copy(motion = AIUXMotion.Reduced).toAIEMotion(),
        )
    }

    @Test
    fun composerSendPayload() {
        val action = aiuxComposerSendAction("  hi ")
        assertEquals("aiux.composer.send", action.id)
        assertEquals("hi", action.payload["text"]?.jsonPrimitive?.content)
        assertEquals(0, action.payload["attachmentIds"]?.jsonArray?.size)
    }
}
