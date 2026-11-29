import AIUXSwiftUI
import Foundation

// MARK: - Script player
//
// Plays a `DemoScript` through a session backend (the real core in the app) and
// answers the actions the views emit, following the player rules in
// `design/fixtures/demo/README.md`.

/// A short line for the reader: an action the host received, or a problem.
public struct DemoNotice: Equatable, Identifiable, Sendable {
    public let id: Int
    public let text: String
}

@MainActor
public final class ScriptPlayer: ObservableObject {
    public enum Phase: Equatable, Sendable {
        case idle
        /// The intro is playing; no run is active.
        case intro
        case running
        case awaitingApproval
    }

    public nonisolated static let sessionId = "demo-live"

    /// A restart replaces the store, so views start over with it.
    @Published public private(set) var store: AIUXSessionStore
    @Published public private(set) var phase: Phase = .idle
    @Published public private(set) var notice: DemoNotice?

    public let script: DemoScript
    /// Events the core refused. A correct script leaves this empty.
    public private(set) var rejectedEvents: [String] = []
    /// Turns started since the last restart; the `{n}` of the latest one.
    public private(set) var turnNumber = 0

    private let makeBackend: () -> AIUXSessionBackend
    private let sleep: (Int) async throws -> Void

    private var started = false
    private var playback: Task<Void, Never>?
    private var sequence = 0
    private var eventCount = 0
    private var noticeCount = 0
    private var lastTurn: (index: Int, prompt: String)?
    /// The approval the running turn asked for and has not had answered.
    private var pendingApproval: String?
    /// An answer given while the steps were still playing.
    private var queuedDecision: String?
    private var introRemaining: [DemoTimedEvent] = []

    public init(
        script: DemoScript,
        makeBackend: @escaping () -> AIUXSessionBackend = ScriptPlayer.coreBackend,
        sleep: @escaping (Int) async throws -> Void = { try await Task.sleep(for: .milliseconds($0)) }
    ) {
        self.script = script
        self.makeBackend = makeBackend
        self.sleep = sleep
        store = AIUXSessionStore(backend: makeBackend())
    }

    /// A new session in the Rust core.
    public nonisolated static func coreBackend() -> AIUXSessionBackend {
        do {
            return try UniFFIBackend.create(configJson: #"{"sessionId":"\#(sessionId)"}"#)
        } catch {
            return FailingBackend(error: error)
        }
    }

    // MARK: - Lifecycle

    /// Creates the session and plays the intro. Later calls do nothing.
    public func start() {
        guard !started else { return }
        started = true
        dispatch("session.created", [
            "session": [
                "id": .string(Self.sessionId),
                "title": .string(script.title),
                "createdAt": .string(Self.now()),
            ],
        ])
        phase = .intro
        introRemaining = script.intro.flatMap { $0.events(turn: 0, prompt: "") }
        playback = Task { [weak self] in
            while let self, let next = self.introRemaining.first {
                guard await self.wait(next.delayMs) else { return }
                self.introRemaining.removeFirst()
                self.dispatch(next.type, next.payload)
            }
            guard !Task.isCancelled else { return }
            self?.phase = .idle
        }
    }

    /// Starts the demo again from the beginning.
    public func restart() {
        stopPlayback()
        store = AIUXSessionStore(backend: makeBackend())
        started = false
        sequence = 0
        turnNumber = 0
        lastTurn = nil
        rejectedEvents = []
        introRemaining = []
        notice = nil
        start()
    }

    /// Returns once nothing is playing: finished, stopped or waiting for the
    /// reader.
    public func settle() async {
        while let task = playback {
            await task.value
            if playback == task { return }
        }
    }

    // MARK: - Actions

    /// Answers one action emitted by the views.
    public func handle(_ action: AIUXAction) {
        switch action.id {
        case AIUXAction.composerSend:
            send(action.payload["text"]?.stringValue ?? "")
        case AIUXAction.suggestionSelect:
            send(action.payload["prompt"]?.stringValue ?? "")
        case AIUXAction.composerChange:
            break // Draft keystrokes.
        case AIUXAction.composerCancel:
            cancel()
        case AIUXAction.approvalResolve:
            resolve(
                approvalId: action.payload["approvalId"]?.stringValue ?? "",
                decision: action.payload["decision"]?.stringValue ?? ""
            )
        case AIUXAction.checkpointRestore:
            restart()
        case AIUXAction.errorRetry:
            retry()
        default:
            show(Self.describe(action))
        }
    }

    /// Starts the turn that `text` picks. Ignored while a run is active.
    public func send(_ text: String) {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        guard phase == .idle || phase == .intro else {
            show("A run is already active")
            return
        }
        guard let index = script.turnIndex(for: text, after: lastTurn?.index) else { return }
        finishIntro()
        beginTurn(index, prompt: text)
    }

    /// Presses the first suggestion on screen, or sends the first prompt.
    public func sendFirstSuggestion() {
        let offered = store.snapshot.messages.last?.parts.lazy.compactMap { part -> String? in
            guard case .suggestions(_, let items) = part, let item = items.first else { return nil }
            return item.prompt ?? item.label
        }.first
        if let prompt = offered ?? script.turns.first?.prompt { send(prompt) }
    }

    /// Stops the active run, expires its pending approval and marks streaming
    /// messages cancelled.
    public func cancel() {
        guard phase != .idle else { return }
        let approvalId = pendingApproval
        stopPlayback()
        if let approvalId { resolveApproval(approvalId, decision: "expired") }
        let runId = "run-\(turnNumber)"
        // The core rejects events for a run or message it does not hold.
        if store.snapshot.runs.contains(where: { $0.id == runId && $0.status == .running }) {
            dispatch("run.cancelled", ["runId": .string(runId), "reason": "Stopped by the reader"])
        }
        for message in store.snapshot.messages where message.status == .streaming {
            dispatch("message.updated", ["messageId": .string(message.id), "status": "cancelled"])
        }
    }

    /// Answers the approval the turn is waiting on and plays that branch.
    public func resolve(approvalId: String, decision: String) {
        guard approvalId == pendingApproval, queuedDecision == nil,
              decision == "approved" || decision == "rejected"
        else {
            show("No run is waiting for this approval")
            return
        }
        if phase == .awaitingApproval {
            playBranch(decision)
        } else {
            queuedDecision = decision
        }
    }

    /// Runs the latest turn again.
    public func retry() {
        guard phase == .idle, let lastTurn else { return }
        beginTurn(lastTurn.index, prompt: lastTurn.prompt)
    }

    public func dismissNotice(_ id: Int) {
        if notice?.id == id { notice = nil }
    }

    public func show(_ text: String) {
        noticeCount += 1
        notice = DemoNotice(id: noticeCount, text: text)
    }

    // MARK: - Playing

    private func finishIntro() {
        guard phase == .intro else { return }
        playback?.cancel()
        playback = nil
        for event in introRemaining { dispatch(event.type, event.payload) }
        introRemaining = []
        phase = .idle
    }

    private func beginTurn(_ index: Int, prompt: String) {
        turnNumber += 1
        let n = turnNumber
        lastTurn = (index, prompt)
        pendingApproval = nil
        queuedDecision = nil

        let messageId = "user-\(n)"
        dispatch("message.created", [
            "message": ["id": .string(messageId), "role": "user", "status": "complete"],
        ])
        dispatch("part.added", [
            "messageId": .string(messageId),
            "part": ["id": .string("\(messageId)-text"), "type": "text", "text": .string(prompt)],
        ])
        dispatch("run.started", [
            "run": ["id": .string("run-\(n)"), "status": "running", "startedAt": .string(Self.now())],
        ])

        let turn = script.turns[index]
        play(turn.steps.flatMap { $0.events(turn: n, prompt: prompt) }) { player in
            guard turn.branches, player.pendingApproval != nil else {
                player.phase = .idle
                return
            }
            if let decision = player.queuedDecision {
                player.playBranch(decision)
            } else {
                player.phase = .awaitingApproval
            }
        }
    }

    private func playBranch(_ decision: String) {
        guard let approvalId = pendingApproval, let lastTurn else { return }
        pendingApproval = nil
        queuedDecision = nil
        resolveApproval(approvalId, decision: decision)
        let turn = script.turns[lastTurn.index]
        let steps = (decision == "approved" ? turn.onApprove : turn.onReject) ?? []
        play(steps.flatMap { $0.events(turn: turnNumber, prompt: lastTurn.prompt) }) { player in
            player.phase = .idle
        }
    }

    private func resolveApproval(_ approvalId: String, decision: String) {
        dispatch("approval.resolved", [
            "approvalId": .string(approvalId),
            "resolution": [
                "decision": .string(decision),
                "resolvedBy": "user",
                "resolvedAt": .string(Self.now()),
            ],
        ])
    }

    private func play(_ events: [DemoTimedEvent], then finish: @escaping (ScriptPlayer) -> Void) {
        phase = .running
        playback = Task { [weak self] in
            for event in events {
                guard let self, await self.wait(event.delayMs) else { return }
                self.dispatch(event.type, event.payload)
                if event.type == "approval.requested" {
                    self.pendingApproval = event.payload["approval"]?["id"]?.stringValue
                }
            }
            guard let self, !Task.isCancelled else { return }
            finish(self)
        }
    }

    /// False when playback was stopped, during the wait or before it.
    private func wait(_ milliseconds: Int) async -> Bool {
        if milliseconds > 0 {
            do { try await sleep(milliseconds) } catch { return false }
        }
        return !Task.isCancelled
    }

    private func stopPlayback() {
        playback?.cancel()
        playback = nil
        pendingApproval = nil
        queuedDecision = nil
        introRemaining = []
        phase = .idle
    }

    // MARK: - Dispatch

    private func dispatch(_ type: String, _ payload: [String: AIUXJSONValue]) {
        var payload = payload
        if payload["protocolVersion"] == nil {
            payload["protocolVersion"] = .string(AIUXSwiftUI.protocolVersion)
        }
        eventCount += 1
        let envelope: AIUXJSONValue = [
            "eventId": .string("demo-live-\(eventCount)"),
            "sessionId": .string(Self.sessionId),
            "sequence": .int(Int64(sequence)),
            "timestamp": .string(Self.now()),
            "type": .string(type),
            "protocolVersion": .string(AIUXSwiftUI.protocolVersion),
            "payload": .object(payload),
        ]
        do {
            try store.ingest(eventJson: Self.json(envelope))
            // A refused event leaves the core waiting for the same sequence,
            // so only an accepted one uses it up.
            sequence += 1
        } catch {
            rejectedEvents.append("\(type): \(error)")
            show("The core rejected \(type)")
        }
    }

    // MARK: - Formatting

    /// The action id and payload, as the host receives them.
    static func describe(_ action: AIUXAction) -> String {
        "\(action.id) \(json(.object(action.payload)))"
    }

    private static func json(_ value: AIUXJSONValue) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        // An `AIUXJSONValue` always encodes.
        return (try? encoder.encode(value)).map { String(decoding: $0, as: UTF8.self) } ?? "{}"
    }

    private static func now() -> String {
        ISO8601DateFormatter().string(from: Date())
    }
}
