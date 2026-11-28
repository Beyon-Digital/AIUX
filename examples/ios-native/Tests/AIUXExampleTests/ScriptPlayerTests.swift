import XCTest
@testable import AIUXExampleApp
import AIUXSwiftUI

/// The live demo's script and player, over the real core.
@MainActor
final class ScriptPlayerTests: XCTestCase {

    // MARK: - Fixtures

    /// Two turns: one plain, one that stops at an approval.
    private func script() throws -> DemoScript {
        try DemoScript.decode(Data(#"""
        {
          "title": "Test script",
          "intro": [
            {"type": "message.created", "payload": {"message": {"id": "intro", "role": "assistant", "status": "complete"}}},
            {"delayMs": 5, "type": "part.added", "payload": {"messageId": "intro", "part": {"id": "intro-next", "type": "suggestions", "items": [
              {"id": "second", "label": "Second", "prompt": "Second prompt"}
            ]}}}
          ],
          "turns": [
            {"id": "first", "label": "First", "prompt": "First prompt", "steps": [
              {"type": "message.created", "payload": {"message": {"id": "a-{n}", "role": "assistant", "status": "streaming"}}},
              {"type": "part.added", "payload": {"messageId": "a-{n}", "part": {"id": "t-{n}", "type": "text", "text": ""}}},
              {"delayMs": 10, "stream": {"messageId": "a-{n}", "partId": "t-{n}", "text": "Turn {n}: {prompt}", "chunkChars": 3, "everyMs": 7}},
              {"delayMs": 500, "type": "message.updated", "payload": {"messageId": "a-{n}", "status": "complete"}},
              {"type": "run.completed", "payload": {"runId": "run-{n}"}}
            ]},
            {"id": "second", "label": "Second", "prompt": "Second prompt",
             "steps": [
               {"type": "message.created", "payload": {"message": {"id": "a-{n}", "role": "assistant", "status": "streaming"}}},
               {"type": "part.added", "payload": {"messageId": "a-{n}", "part": {"id": "p-{n}", "type": "approval", "approvalId": "ap-{n}"}}},
               {"type": "approval.requested", "payload": {"approval": {"id": "ap-{n}", "prompt": "Go on?", "status": "requested"}}}
             ],
             "onApprove": [
               {"type": "part.added", "payload": {"messageId": "a-{n}", "part": {"id": "r-{n}", "type": "text", "text": "yes"}}},
               {"type": "message.updated", "payload": {"messageId": "a-{n}", "status": "complete"}},
               {"type": "run.completed", "payload": {"runId": "run-{n}"}}
             ],
             "onReject": [
               {"type": "part.added", "payload": {"messageId": "a-{n}", "part": {"id": "r-{n}", "type": "text", "text": "no"}}},
               {"type": "message.updated", "payload": {"messageId": "a-{n}", "status": "complete"}},
               {"type": "run.completed", "payload": {"runId": "run-{n}"}}
             ]}
          ]
        }
        """#.utf8))
    }

    private func player(_ script: DemoScript) -> ScriptPlayer {
        ScriptPlayer(script: script, sleep: { _ in await Task.yield() })
    }

    private func text(of messageId: String, in player: ScriptPlayer) -> [String] {
        let message = player.store.snapshot.messages.first { $0.id == messageId }
        return (message?.parts ?? []).compactMap {
            if case .text(_, let text) = $0 { return text }
            return nil
        }
    }

    private func startedPlayer() async throws -> ScriptPlayer {
        let player = player(try script())
        player.start()
        await player.settle()
        return player
    }

    // MARK: - Turn selection

    func testExactPromptPicksItsTurnOtherwiseTheNextOneWrapping() throws {
        let script = try script()
        XCTAssertEqual(script.turnIndex(for: "Second prompt", after: nil), 1)
        XCTAssertEqual(script.turnIndex(for: "First prompt", after: 0), 0)
        XCTAssertEqual(script.turnIndex(for: "anything", after: nil), 0)
        XCTAssertEqual(script.turnIndex(for: "anything", after: 0), 1)
        XCTAssertEqual(script.turnIndex(for: "anything", after: 1), 0)
        XCTAssertEqual(script.turnIndex(for: "second prompt", after: nil), 0, "match is exact")
        XCTAssertNil(DemoScript(title: "empty", turns: []).turnIndex(for: "x", after: nil))
    }

    // MARK: - Substitution and streaming

    func testPlaceholdersAreReplacedInEveryString() throws {
        let step = try JSONDecoder().decode(DemoStep.self, from: Data(#"""
        {"delayMs": 4, "type": "part.added", "payload": {"messageId": "a-{n}", "list": [{"v": "run-{n} {prompt}"}], "count": 3}}
        """#.utf8))
        let event = try XCTUnwrap(step.events(turn: 12, prompt: "keep {n} literal").first)
        XCTAssertEqual(event.delayMs, 4)
        XCTAssertEqual(event.payload["messageId"], "a-12")
        XCTAssertEqual(event.payload["list"], [["v": "run-12 keep {n} literal"]])
        XCTAssertEqual(event.payload["count"], 3)
    }

    func testStreamExpandsIntoChunksWithoutSplittingCharacters() throws {
        let step = try JSONDecoder().decode(DemoStep.self, from: Data(#"""
        {"delayMs": 20, "stream": {"messageId": "a-{n}", "partId": "t-{n}", "text": "né👩‍👩‍👧 {prompt}", "chunkChars": 2, "everyMs": 9}}
        """#.utf8))
        let events = step.events(turn: 2, prompt: "ok")
        XCTAssertEqual(events.map(\.type), Array(repeating: "text.delta", count: events.count))
        XCTAssertEqual(events.map(\.delayMs), [20, 9, 9])
        XCTAssertEqual(events.compactMap { $0.payload["delta"]?.stringValue }, ["né", "👩‍👩‍👧 ", "ok"])
        XCTAssertEqual(events.first?.payload["partId"], "t-2")
    }

    func testTurnStreamsWithItsNumberAndPrompt() async throws {
        let player = try await startedPlayer()
        player.send("hello")
        await player.settle()
        player.send("First prompt")
        await player.settle()

        XCTAssertEqual(text(of: "user-1", in: player), ["hello"])
        XCTAssertEqual(text(of: "a-1", in: player), ["Turn 1: hello"])
        XCTAssertEqual(text(of: "a-2", in: player), ["Turn 2: First prompt"])
        XCTAssertEqual(player.store.snapshot.runs.map(\.id), ["run-1", "run-2"])
        XCTAssertEqual(player.store.snapshot.runs.map(\.status), [.completed, .completed])
        XCTAssertEqual(player.phase, .idle)
        XCTAssertEqual(player.rejectedEvents, [])
    }

    func testSendDuringTheIntroFinishesItFirst() throws {
        let player = player(try script())
        player.start()
        XCTAssertEqual(player.phase, .intro)
        player.send("First prompt")
        XCTAssertEqual(player.store.snapshot.messages.map(\.id), ["intro", "user-1"])
        XCTAssertEqual(player.store.snapshot.messages.first?.parts.count, 1)
        player.cancel()
    }

    func testFirstSuggestionIsSent() async throws {
        let player = try await startedPlayer()
        player.sendFirstSuggestion()
        await player.settle()
        XCTAssertEqual(text(of: "user-1", in: player), ["Second prompt"])
        XCTAssertEqual(player.phase, .awaitingApproval)
    }

    // MARK: - Approval

    private func awaitingApproval() async throws -> ScriptPlayer {
        let player = try await startedPlayer()
        player.handle(AIUXAction(id: AIUXAction.suggestionSelect, payload: ["prompt": "Second prompt"]))
        await player.settle()
        XCTAssertEqual(player.phase, .awaitingApproval)
        XCTAssertEqual(player.store.snapshot.activeRunId, "run-1")
        return player
    }

    private func answer(_ player: ScriptPlayer, _ decision: String, approval: String = "ap-1") {
        player.handle(AIUXAction(id: AIUXAction.approvalResolve, payload: [
            "approvalId": .string(approval), "decision": .string(decision),
        ]))
    }

    func testApprovePlaysTheApproveBranch() async throws {
        let player = try await awaitingApproval()
        answer(player, "approved")
        await player.settle()
        XCTAssertEqual(text(of: "a-1", in: player), ["yes"])
        XCTAssertEqual(player.store.snapshot.approvals.first?.status, .approved)
        XCTAssertNil(player.store.snapshot.activeRunId)
        XCTAssertEqual(player.phase, .idle)
        XCTAssertEqual(player.rejectedEvents, [])
    }

    func testRejectPlaysTheRejectBranch() async throws {
        let player = try await awaitingApproval()
        answer(player, "rejected")
        await player.settle()
        XCTAssertEqual(text(of: "a-1", in: player), ["no"])
        XCTAssertEqual(player.store.snapshot.approvals.first?.status, .rejected)
        XCTAssertNil(player.store.snapshot.activeRunId)
        XCTAssertEqual(player.rejectedEvents, [])
    }

    func testUnknownApprovalAndSecondSendAreIgnored() async throws {
        let player = try await awaitingApproval()
        answer(player, "approved", approval: "someone-else")
        XCTAssertEqual(player.phase, .awaitingApproval)
        XCTAssertNotNil(player.notice)
        player.send("First prompt")
        XCTAssertEqual(player.turnNumber, 1)
        XCTAssertEqual(player.store.snapshot.runs.count, 1)
    }

    // MARK: - Cancel

    func testCancelMidStreamStopsAndMarksTheMessage() async throws {
        let reached = expectation(description: "waiting mid-turn")
        let player = ScriptPlayer(script: try script(), sleep: { milliseconds in
            guard milliseconds == 500 else { return await Task.yield() }
            reached.fulfill()
            try await Task.sleep(for: .seconds(60))
        })
        player.start()
        await player.settle()
        player.send("First prompt")
        await fulfillment(of: [reached], timeout: 5)

        player.handle(AIUXAction(id: AIUXAction.composerCancel))
        await player.settle()

        XCTAssertEqual(player.phase, .idle)
        XCTAssertEqual(player.store.snapshot.runs.first?.status, .cancelled)
        XCTAssertEqual(player.store.snapshot.messages.last?.status, .cancelled)
        XCTAssertNil(player.store.snapshot.activeRunId)
        XCTAssertEqual(player.rejectedEvents, [])

        // Sequences stay contiguous, so the next turn still applies.
        player.send("Second prompt")
        await player.settle()
        XCTAssertEqual(player.store.snapshot.activeRunId, "run-2")
        XCTAssertEqual(player.rejectedEvents, [])
    }

    func testCancelWhileWaitingForApproval() async throws {
        let player = try await awaitingApproval()
        player.cancel()
        XCTAssertEqual(player.store.snapshot.approvals.first?.status, .expired)
        XCTAssertEqual(player.store.snapshot.runs.first?.status, .cancelled)
        XCTAssertEqual(player.store.snapshot.messages.last?.status, .cancelled)
        answer(player, "approved")
        await player.settle()
        XCTAssertEqual(player.store.snapshot.approvals.first?.status, .expired)
        XCTAssertEqual(player.rejectedEvents, [])
    }

    func testCancelBeforeTheFirstScriptedEvent() async throws {
        let player = try await startedPlayer()
        player.send("First prompt")
        player.cancel()
        await player.settle()
        XCTAssertEqual(player.store.snapshot.messages.map(\.id), ["intro", "user-1"])
        XCTAssertEqual(player.store.snapshot.runs.first?.status, .cancelled)
        XCTAssertEqual(player.rejectedEvents, [])
    }

    // MARK: - Restore, retry, other actions

    func testRetryRunsTheSameTurnAndRestoreStartsOver() async throws {
        let player = try await startedPlayer()
        player.send("something")
        await player.settle()
        player.handle(AIUXAction(id: AIUXAction.errorRetry))
        await player.settle()
        XCTAssertEqual(text(of: "a-2", in: player), ["Turn 2: something"])

        let before = ObjectIdentifier(player.store)
        player.handle(AIUXAction(id: AIUXAction.checkpointRestore, payload: ["checkpointId": "c"]))
        await player.settle()
        XCTAssertNotEqual(ObjectIdentifier(player.store), before)
        XCTAssertEqual(player.store.snapshot.messages.map(\.id), ["intro"])
        XCTAssertTrue(player.store.snapshot.runs.isEmpty)
        XCTAssertEqual(player.turnNumber, 0)
        XCTAssertEqual(player.rejectedEvents, [])
    }

    func testOtherActionsAreShown() async throws {
        let player = try await startedPlayer()
        player.handle(AIUXAction(id: "report.open", payload: ["reportId": "r1"]))
        XCTAssertEqual(player.notice?.text, #"report.open {"reportId":"r1"}"#)
    }

    func testARefusedEventDoesNotStrandLaterOnes() async throws {
        var script = try script()
        let bad = try JSONDecoder().decode(DemoStep.self, from: Data(#"""
        {"type": "message.updated", "payload": {"messageId": "missing", "status": "complete"}}
        """#.utf8))
        script.turns[0].steps.insert(bad, at: 0)
        let player = player(script)
        player.start()
        await player.settle()
        player.send("First prompt")
        await player.settle()
        XCTAssertEqual(player.rejectedEvents.count, 1)
        XCTAssertEqual(player.store.snapshot.runs.first?.status, .completed)
    }

    // MARK: - Scripts

    /// Every path of a script, each from a fresh session.
    private func playEveryPath(of script: DemoScript) async throws {
        for turn in script.turns {
            for decision in turn.branches ? ["approved", "rejected"] : [""] {
                let player = player(script)
                player.start()
                await player.settle()
                player.send(turn.prompt)
                await player.settle()
                if turn.branches {
                    XCTAssertEqual(player.phase, .awaitingApproval, turn.id)
                    let approval = player.store.snapshot.approvals.last { $0.status == .requested }
                    answer(player, decision, approval: try XCTUnwrap(approval?.id, turn.id))
                    await player.settle()
                }
                let name = "\(turn.id) \(decision)"
                XCTAssertEqual(player.rejectedEvents, [], name)
                XCTAssertEqual(player.phase, .idle, name)
                XCTAssertNil(player.store.snapshot.activeRunId, name)
                XCTAssertFalse(player.store.snapshot.messages.contains { $0.status == .streaming }, name)
                XCTAssertNil(player.store.lastError, name)
            }
        }
    }

    func testStandInPlaysEveryPath() async throws {
        try await playEveryPath(of: .standIn)
    }

    func testRepositoryScenarioPlaysEveryPath() async throws {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // AIUXExampleTests/
            .deletingLastPathComponent() // Tests/
            .deletingLastPathComponent() // ios-native/
            .deletingLastPathComponent() // examples/
            .deletingLastPathComponent() // repo root
            .appendingPathComponent("design/fixtures/demo/scenario.json")
        try XCTSkipUnless(FileManager.default.fileExists(atPath: url.path), "no scenario.json")
        let script = try DemoScript.decode(Data(contentsOf: url))
        try await playEveryPath(of: script)

        // And all of them in one session, in order.
        let player = player(script)
        player.start()
        await player.settle()
        for turn in script.turns {
            player.send(turn.prompt)
            await player.settle()
            if player.phase == .awaitingApproval {
                let approval = player.store.snapshot.approvals.last { $0.status == .requested }
                answer(player, "approved", approval: try XCTUnwrap(approval?.id))
                await player.settle()
            }
        }
        XCTAssertEqual(player.rejectedEvents, [])
        XCTAssertEqual(player.store.snapshot.runs.count, script.turns.count)
    }
}
