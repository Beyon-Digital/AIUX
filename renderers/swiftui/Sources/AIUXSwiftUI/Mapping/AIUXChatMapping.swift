import Foundation
#if canImport(AIUXElements)
import AIUXElements
#endif

// MARK: - Snapshot -> element data
//
// The pure mapping from a session snapshot to the element contract
// (`AIEChatData`), the Swift twin of `renderers/web/src/mapping.ts`.
//
// Kinds without an element (artifact, status, progress, surface, error, unknown
// kinds and dangling references) stay in place as `.unsupported(type: key)`;
// `AIUXChatModel.nativeParts[key]` holds the protocol part, which
// `AIConversation` draws with the protocol views.

/// A session snapshot as element data.
public struct AIUXChatModel: Equatable, Sendable {
    public var chat: AIEChatData
    /// Tools, approvals, artifacts and surfaces outside every message.
    public var activity: [AIEChatPartData]
    /// Protocol parts drawn by the protocol views, keyed by the `type` of their
    /// `.unsupported` placeholder.
    public var nativeParts: [String: AIUXPart]

    /// The protocol part behind a placeholder, or nil for an element part.
    public func nativePart(for part: AIEChatPartData) -> AIUXPart? {
        guard case .unsupported(let key) = part else { return nil }
        return nativeParts[key]
    }
}

/// Host inputs of the mapping.
public struct AIUXChatMappingOptions: Sendable {
    /// Merged over the session's capabilities; these win.
    public var capabilities: [AIUXCapability]
    /// Which image attachment URLs may be loaded. Others lose their `url`.
    public var allowsImageURL: AIUXRemoteURLPolicy

    /// Without a policy: `https`, `aiux`, `data:image/` and relative paths.
    public init(capabilities: [AIUXCapability] = [], allowsImageURL: AIUXRemoteURLPolicy? = nil) {
        self.capabilities = capabilities
        self.allowsImageURL = allowsImageURL ?? aiuxDefaultRemoteURLPolicy
    }
}

/// Maps session snapshots onto element data. Never mutates the snapshot.
public enum AIUXChatMapping {
    public static func chatModel(
        from snapshot: AIUXSnapshot,
        options: AIUXChatMappingOptions = AIUXChatMappingOptions()
    ) -> AIUXChatModel {
        chatModel(from: snapshot, capabilities: options.capabilities, allowsImageURL: options.allowsImageURL)
    }

    /// For views, whose environment policy loses its `Sendable` annotation.
    static func chatModel(
        from snapshot: AIUXSnapshot,
        capabilities: [AIUXCapability] = [],
        allowsImageURL: @escaping (URL) -> Bool
    ) -> AIUXChatModel {
        var mapper = AIUXChatMapper(snapshot: snapshot, allowsImageURL: allowsImageURL)
        var messages = snapshot.messages.map { mapper.message($0) }

        // On a reply that has finished: a streaming one still needs "Thinking".
        if let usage = contextPart(snapshot.runs),
           let reply = messages.lastIndex(where: { $0.role == .assistant && $0.streaming != true }) {
            messages[reply].parts?.append(usage)
        }

        let status: AIEChatStatus = mapper.live
            ? .streaming
            : (snapshot.runs.last?.status == .failed ? .error : .ready)
        var enabled: [String: Bool] = [:]
        for capability in (snapshot.session?.capabilities ?? []) + capabilities {
            enabled[capability.id] = capability.enabled
        }

        let activity = mapper.activity(snapshot)
        return AIUXChatModel(
            chat: AIEChatData(
                messages: messages,
                input: AIEPromptInputData(status: status, canAttach: enabled["files.upload"] ?? true),
                status: status
            ),
            activity: activity,
            nativeParts: mapper.natives
        )
    }

    /// Context-window usage of the latest run that reports it.
    private static func contextPart(_ runs: [AIUXRun]) -> AIEChatPartData? {
        guard let run = runs.last(where: { $0.usage != nil }),
              let usage = run.usage,
              // Without a window size there is no percentage to show.
              let maxTokens = usage.maxTokens, maxTokens > 0
        else { return nil }
        let (sum, overflow) = (usage.inputTokens ?? 0).addingReportingOverflow(usage.outputTokens ?? 0)
        return .context(id: "context-\(run.id)", data: AIEContextData(
            usedTokens: usage.totalTokens ?? (overflow ? Int.max : sum),
            maxTokens: maxTokens,
            inputTokens: usage.inputTokens,
            outputTokens: usage.outputTokens,
            reasoningTokens: usage.reasoningTokens,
            cachedTokens: usage.cachedTokens,
            costUsd: usage.costUsd,
            modelId: usage.modelId
        ))
    }
}

extension AIUXChatModel {
    /// One message mapped against the entities of `snapshot`, for views drawn
    /// outside a conversation.
    static func single(
        _ message: AIUXMessage,
        in snapshot: AIUXSnapshot,
        allowsImageURL: @escaping (URL) -> Bool = aiuxDefaultRemoteURLPolicy
    ) -> AIUXChatModel {
        var scoped = snapshot
        scoped.messages = [message]
        var mapper = AIUXChatMapper(snapshot: scoped, allowsImageURL: allowsImageURL)
        let data = mapper.message(message)
        return AIUXChatModel(chat: AIEChatData(messages: [data]), activity: [], nativeParts: mapper.natives)
    }

    /// One tool (with its approval and progress) as `activity`.
    static func single(_ tool: AIUXTool, in snapshot: AIUXSnapshot) -> AIUXChatModel {
        var scoped = snapshot
        scoped.messages = []
        scoped.tools = [tool]
        var mapper = AIUXChatMapper(snapshot: scoped)
        let parts = mapper.toolParts(tool, scope: "tool")
        return AIUXChatModel(chat: AIEChatData(), activity: parts, nativeParts: mapper.natives)
    }
}

// MARK: - Mapper

/// Lookups shared by every message of one snapshot, plus the native parts
/// collected on the way.
struct AIUXChatMapper {
    private let tools: [String: AIUXTool]
    private let approvals: [String: AIUXApproval]
    /// Tool id -> the approval shown as part of that tool.
    private var toolApprovals: [String: AIUXApproval] = [:]
    /// Approvals that a tool shows, so they are not drawn on their own.
    private var foldedApprovals: Set<String> = []
    private let referenced: References
    private let allowsImageURL: (URL) -> Bool
    /// A run or message is in progress.
    let live: Bool
    /// `false` once the chat has stopped; nil when nothing says.
    private let streaming: Bool?
    private(set) var natives: [String: AIUXPart] = [:]
    /// Tools and approvals already drawn: each gets one row per snapshot.
    private var drawnTools: Set<String> = []
    private var drawnApprovals: Set<String> = []

    private struct References {
        var tools: Set<String> = []
        var approvals: Set<String> = []
        var artifacts: Set<String> = []
        var surfaces: Set<String> = []

        init(_ messages: [AIUXMessage]) {
            for part in messages.flatMap(\.parts) {
                switch part {
                case .tool(_, let id): tools.insert(id)
                case .approval(_, let id): approvals.insert(id)
                case .artifact(_, let id): artifacts.insert(id)
                case .surface(_, let id): surfaces.insert(id)
                default: break
                }
            }
        }
    }

    init(snapshot: AIUXSnapshot, allowsImageURL: @escaping (URL) -> Bool = aiuxDefaultRemoteURLPolicy) {
        tools = Dictionary(snapshot.tools.map { ($0.id, $0) }, uniquingKeysWith: { _, last in last })
        approvals = Dictionary(snapshot.approvals.map { ($0.id, $0) }, uniquingKeysWith: { _, last in last })
        referenced = References(snapshot.messages)
        self.allowsImageURL = allowsImageURL

        for approval in snapshot.approvals {
            guard let toolId = approval.toolId, tools[toolId] != nil else { continue }
            // An approval placed in a message without its tool stays where it was put.
            if !referenced.tools.contains(toolId), referenced.approvals.contains(approval.id) {
                continue
            }
            // A pending request wins; otherwise the latest.
            if toolApprovals[toolId]?.status != .requested {
                toolApprovals[toolId] = approval
            }
        }
        foldedApprovals = Set(toolApprovals.values.map(\.id))

        live = snapshot.activeRunId != nil || snapshot.messages.contains { $0.status == .streaming }
        if live {
            streaming = true
        } else if let last = snapshot.runs.last, last.status != .running {
            streaming = false
        } else {
            streaming = nil
        }
    }

    // MARK: Messages

    /// One protocol message as element data.
    mutating func message(_ message: AIUXMessage) -> AIEChatMessageData {
        var parts: [AIEChatPartData] = []
        var attachments: [AIEAttachmentData] = []
        // Citation ids dropped as duplicates -> the id that stayed.
        var aliases: [String: String] = [:]
        // Text parts drawn as written rather than as markdown.
        var literal: [String] = []
        // Index of the sources part that consecutive citations join.
        var sourcesIndex: Int?
        let stopped = message.status == .cancelled || message.status == .failed

        for part in message.parts {
            if case .citation(let partID, let citation) = part {
                let source = Self.source(citation, partID: partID)
                if let index = sourcesIndex, case .sources(let id, var data) = parts[index] {
                    if !source.url.isEmpty, let kept = data.sources.first(where: { $0.url == source.url }) {
                        aliases[source.id] = kept.id
                    } else {
                        data.sources.append(source)
                        parts[index] = .sources(id: id, data: data)
                    }
                } else {
                    sourcesIndex = parts.count
                    parts.append(.sources(id: partID, data: AIESourcesData(sources: [source])))
                }
                continue
            }
            sourcesIndex = nil

            switch part {
            case .text(let id, let text):
                literal.append(id)
                parts.append(.text(id: id, text: text))
            case .markdown(let id, let markdown):
                // Only the assistant writes markdown.
                if message.role != .assistant { literal.append(id) }
                parts.append(.text(id: id, text: markdown))
            case .code(let id, let code, let language):
                parts.append(.text(id: id, text: Self.fencedCode(code, language: language)))
            case .image(let id, let attachment):
                attachments.append(self.attachment(attachment, partID: id, image: true))
            case .attachment(let id, let attachment):
                attachments.append(self.attachment(attachment, partID: id, image: false))
            case .tool(_, let toolID):
                if let tool = tools[toolID] {
                    if drawnTools.insert(toolID).inserted {
                        parts.append(contentsOf: toolParts(tool, scope: message.id, stopped: stopped))
                    }
                } else {
                    parts.append(native(part, scope: message.id))
                }
            case .approval(_, let approvalID):
                if let approval = approvals[approvalID] {
                    if !foldedApprovals.contains(approvalID), drawnApprovals.insert(approvalID).inserted {
                        parts.append(confirmation(approval))
                    }
                } else {
                    parts.append(native(part, scope: message.id))
                }
            default:
                parts.append(element(part) ?? native(part, scope: message.id))
            }
        }

        if stopped { parts = parts.map(Self.settled) }

        if !aliases.isEmpty {
            parts = parts.map { part in
                guard case .text(let id, let text) = part, !literal.contains(id) else { return part }
                return .text(id: id, text: Self.rewriteCitations(text, aliases: aliases))
            }
        }

        let failedSilently = message.status == .failed
            && !message.parts.contains { $0.kind == "error" }

        let role: AIEMessageRole
        let header: String?
        switch message.role {
        case .user: (role, header) = (.user, nil)
        case .assistant: (role, header) = (.assistant, nil)
        case .system: (role, header) = (.system, "System")
        case .tool: (role, header) = (.assistant, "Tool")
        }

        var data = AIEChatMessageData(
            id: message.id,
            role: role,
            parts: parts,
            streaming: message.status == .streaming ? true : nil,
            attachments: attachments.isEmpty ? nil : attachments,
            header: header,
            footer: message.status == .cancelled ? "Stopped" : nil,
            errorText: failedSilently ? "Response failed" : nil
        )
        // Always set outside assistant messages, where code parts are the exception.
        data.literalTextParts = literal.isEmpty && role == .assistant ? nil : literal
        return data
    }

    /// Tools, approvals, artifacts and surfaces that no message refers to.
    mutating func activity(_ snapshot: AIUXSnapshot) -> [AIEChatPartData] {
        var parts: [AIEChatPartData] = []
        for tool in snapshot.tools
        where !referenced.tools.contains(tool.id) && drawnTools.insert(tool.id).inserted {
            parts.append(contentsOf: toolParts(tool, scope: "activity"))
        }
        for approval in snapshot.approvals
        where !referenced.approvals.contains(approval.id) && !foldedApprovals.contains(approval.id)
            && drawnApprovals.insert(approval.id).inserted {
            parts.append(confirmation(approval))
        }
        for artifact in snapshot.artifacts where !referenced.artifacts.contains(artifact.id) {
            let part = AIUXPart.artifact(id: "activity-artifact-\(artifact.id)", artifactId: artifact.id)
            parts.append(native(part, scope: "activity"))
        }
        for surface in snapshot.surfaces where !referenced.surfaces.contains(surface.id) {
            let part = AIUXPart.surface(id: "activity-surface-\(surface.id)", surfaceId: surface.id)
            parts.append(native(part, scope: "activity"))
        }
        return parts
    }

    private mutating func native(_ part: AIUXPart, scope: String) -> AIEChatPartData {
        let key = "aiux:\(scope)/\(part.id)"
        natives[key] = part
        return .unsupported(type: key)
    }

    // MARK: Self-contained parts

    /// Parts that need nothing but themselves; nil for every other kind.
    private func element(_ part: AIUXPart) -> AIEChatPartData? {
        switch part {
        case .reasoning(let id, let text, let state, let durationMs):
            return .reasoning(id: id, data: AIEReasoningData(
                text: text, streaming: state == .streaming, durationMs: durationMs
            ))
        case .steps(let id, let steps):
            return stepsPart(steps, id: id)
        case .checkpoint(let id, let label):
            return .checkpoint(AIECheckpointData(id: id, label: label))
        case .suggestions(let id, let items):
            return .suggestion(id: id, data: AIESuggestionData(suggestions: items))
        case .fileTree(let id, let entries, let selectedPath):
            return .fileTree(id: id, data: AIEFileTreeData(entries: entries, selectedPath: selectedPath))
        case .stackTrace(let id, let trace):
            return .stackTrace(id: id, data: AIEStackTraceData(
                errorType: trace.errorType, message: trace.message, frames: trace.frames, raw: trace.raw
            ))
        case .terminal(let id, let terminal):
            return .terminal(id: id, data: AIETerminalData(
                command: terminal.command, output: terminal.output,
                status: terminal.status, exitCode: terminal.exitCode
            ))
        case .testResults(let id, let results):
            return .testResults(id: id, data: AIETestResultsData(
                suites: results.suites, durationMs: results.durationMs
            ))
        default:
            return nil
        }
    }

    // MARK: Steps

    /// Elements draw one level, so nested steps follow their parent.
    private static func flatten(_ items: [AIUXStepItem]) -> [AIUXStepItem] {
        items.flatMap { [$0] + flatten($0.items ?? []) }
    }

    private static func overallStatus(_ steps: AIUXSteps, _ items: [AIUXStepItem]) -> AIEStepStatus {
        if let status = steps.status { return status }
        if items.contains(where: { $0.status == .running }) { return .running }
        if items.contains(where: { $0.status == .error }) { return .error }
        return !items.isEmpty && items.allSatisfy({ $0.status == .complete }) ? .complete : .pending
    }

    private func stepsPart(_ steps: AIUXSteps, id: String) -> AIEChatPartData {
        let items = Self.flatten(steps.items)
        let status = Self.overallStatus(steps, items)
        switch steps.variant {
        case .chainOfThought:
            return .chainOfThought(id: id, data: AIEChainOfThoughtData(
                steps: items.map {
                    AIEChainOfThoughtStepData(
                        id: $0.id, title: $0.title, status: $0.status,
                        detail: $0.detail, results: $0.results
                    )
                },
                running: status == .running,
                title: steps.title
            ))
        case .plan:
            return .plan(id: id, data: AIEPlanData(
                title: steps.title ?? "Plan",
                description: steps.description,
                streaming: status == .running,
                steps: items.map {
                    AIEPlanStepData(id: $0.id, title: $0.title, status: $0.status, detail: $0.detail)
                }
            ))
        case .task:
            return .task(id: id, data: AIETaskData(
                title: steps.title ?? "Task",
                status: status,
                items: items.map { item in
                    AIETaskItemData(
                        id: item.id, title: item.title, status: item.status,
                        icon: item.icon.map { AIETaskIcon(rawValue: $0) ?? .noIcon },
                        files: item.files
                    )
                }
            ))
        case .queue:
            return .queue(id: id, data: AIEQueueData(
                items: items.map { item in
                    // A queue has no failed state, so the failure is written out.
                    let description = item.status == .error
                        ? ["Failed", item.detail].compactMap { $0 }.joined(separator: ": ")
                        : item.detail
                    let queued: AIEQueueStatus = switch item.status {
                    case .running: .inProgress
                    case .complete: .completed
                    case .pending, .error: .pending
                    }
                    return AIEQueueItemData(
                        id: item.id, title: item.title, status: queued, description: description
                    )
                },
                streaming: streaming ?? (status == .running)
            ))
        case .subagent:
            return .subagent(id: id, data: AIESubagentData(
                name: steps.title ?? "subagent",
                status: status,
                model: steps.model,
                durationMs: steps.durationMs,
                task: steps.task,
                tools: steps.tools,
                calls: items.map { AIESubagentCallData(id: $0.id, title: $0.title, status: $0.status) },
                output: steps.output
            ))
        }
    }

    // MARK: Stopped replies

    /// A part of a cancelled or failed message, with nothing left spinning:
    /// nothing streams, running steps and tasks are pending, a running
    /// terminal has failed and running tests are skipped.
    private static func settled(_ part: AIEChatPartData) -> AIEChatPartData {
        func halted(_ status: AIEStepStatus) -> AIEStepStatus {
            status == .running ? .pending : status
        }
        switch part {
        case .reasoning(let id, var data):
            data.streaming = false
            return .reasoning(id: id, data: data)
        case .tool(var data):
            data.streaming = false
            // "Approved and running" has no stopped form of its own.
            if data.state == .approvalResponded {
                data.state = data.input == nil ? .inputStreaming : .inputAvailable
            }
            return .tool(data)
        case .confirmation(var data):
            if data.state == .approvalResponded { data.state = .outputAvailable }
            return .confirmation(data)
        case .chainOfThought(let id, var data):
            data.running = false
            for i in data.steps.indices { data.steps[i].status = halted(data.steps[i].status) }
            return .chainOfThought(id: id, data: data)
        case .plan(let id, var data):
            data.streaming = false
            for i in data.steps.indices { data.steps[i].status = halted(data.steps[i].status) }
            return .plan(id: id, data: data)
        case .task(let id, var data):
            data.status = halted(data.status)
            for i in data.items.indices { data.items[i].status = halted(data.items[i].status) }
            return .task(id: id, data: data)
        case .queue(let id, var data):
            data.streaming = false
            for i in data.items.indices where data.items[i].status == .inProgress {
                data.items[i].status = .pending
            }
            return .queue(id: id, data: data)
        case .subagent(let id, var data):
            data.status = halted(data.status)
            data.calls = data.calls?.map {
                var call = $0
                call.status = halted(call.status)
                return call
            }
            return .subagent(id: id, data: data)
        case .terminal(let id, var data):
            if data.status == .running { data.status = .error }
            return .terminal(id: id, data: data)
        case .testResults(let id, var data):
            for suite in data.suites.indices {
                for i in data.suites[suite].tests.indices
                where data.suites[suite].tests[i].status == .running {
                    data.suites[suite].tests[i].status = .skipped
                }
            }
            return .testResults(id: id, data: data)
        default:
            return part
        }
    }

    // MARK: Tools and approvals

    private static func toolState(_ tool: AIUXTool, _ approval: AIUXApproval?) -> AIEToolState {
        switch approval?.status {
        case .requested: return .approvalRequested
        case .rejected, .expired: return .outputDenied
        case .approved where tool.status == .running: return .approvalResponded
        default: break
        }
        switch tool.status {
        case .completed: return .outputAvailable
        case .failed: return .outputError
        case .running:
            return (tool.input ?? .null) != .null ? .inputAvailable : .inputStreaming
        }
    }

    /// Everything the reader needs to see before deciding.
    private static func approvalDescription(_ approval: AIUXApproval) -> String? {
        var lines: [String] = []
        if let description = approval.description, !description.isEmpty { lines.append(description) }
        if let action = approval.action { lines.append("Runs \(action.id) on approval") }
        if approval.status == .requested, let expiresAt = approval.expiresAt, !expiresAt.isEmpty {
            lines.append("Expires \(expiresAt)")
        }
        return lines.isEmpty ? nil : lines.joined(separator: " · ")
    }

    /// The payload of the action an approval runs, if it has one.
    private static func actionInput(_ approval: AIUXApproval?) -> AIUXJSONValue? {
        guard let payload = approval?.action?.payload, !payload.isEmpty else { return nil }
        return .object(payload)
    }

    /// What the reader is asked to approve: the tool's input, else the action's payload.
    private static func approvalInput(_ tool: AIUXTool?, _ approval: AIUXApproval?) -> AIUXJSONValue? {
        if let input = tool?.input, input != .null { return input }
        return actionInput(approval)
    }

    func confirmation(_ approval: AIUXApproval) -> AIEChatPartData {
        let tool = approval.toolId.flatMap { tools[$0] }
        let requested = approval.status == .requested
        let toolRunning = tool?.status == .running
        let state: AIEConfirmationState = switch approval.status {
        case .requested: .approvalRequested
        case .rejected, .expired: .outputDenied
        case .approved where toolRunning: .approvalResponded
        case .approved, .executed: .outputAvailable
        }
        return .confirmation(AIEConfirmationData(
            id: approval.id,
            title: approval.prompt,
            description: Self.approvalDescription(approval),
            state: state,
            approved: approval.status == .requested
                ? nil
                : approval.status == .approved || approval.status == .executed,
            resolvedLabel: approval.status == .expired ? "Expired" : nil,
            toolName: requested ? tool?.name : nil,
            input: requested ? Self.approvalInput(tool, approval).map(AIEJSONValue.init(aiux:)) : nil
        ))
    }

    /// The tool element, followed by its progress while it runs.
    mutating func toolParts(
        _ tool: AIUXTool, scope: String, stopped: Bool = false
    ) -> [AIEChatPartData] {
        let approval = toolApprovals[tool.id]
        let state = Self.toolState(tool, approval)
        let input = state == .approvalRequested ? Self.approvalInput(tool, approval) : tool.input
        let data = AIEChatPartData.tool(AIEToolData(
            id: tool.id,
            name: tool.name,
            state: state,
            input: input.map(AIEJSONValue.init(aiux:)),
            output: tool.result.map(AIEJSONValue.init(aiux:)),
            errorText: tool.error?.message,
            streaming: streaming,
            approval: approval.map {
                AIEToolApprovalData(id: $0.id, title: $0.prompt, description: Self.approvalDescription($0))
            }
        ))
        guard !stopped, let progress = tool.progress, tool.status == .running,
              state != .approvalRequested, state != .outputDenied
        else { return [data] }
        // The tool element has no meter, so progress follows it.
        return [data, native(.progress(id: "\(tool.id)-progress", progress: progress), scope: scope)]
    }

    // MARK: Citations and attachments

    private static func source(_ citation: AIUXCitation, partID: String) -> AIESourceData {
        let url = citation.uri.map(aiuxSafeURL) ?? ""
        return AIESourceData(
            id: citation.id ?? partID,
            url: url,
            // Without a link there is no host name to fall back to.
            title: citation.title ?? (url.isEmpty ? citation.source ?? "Source" : nil),
            quote: citation.snippet
        )
    }

    private func attachment(_ attachment: AIUXAttachment, partID: String, image: Bool) -> AIEAttachmentData {
        let mediaType = attachment.mimeType ?? (image ? "image/*" : nil)
        let isImage = mediaType?.hasPrefix("image/") == true
        var url = attachment.uri.map(isImage ? aiuxSafeImageSource : aiuxSafeURL) ?? ""
        // The element loads image URLs itself, so the host policy applies here.
        // Inline data is capped before anything decodes it.
        if isImage, !url.isEmpty {
            let allowed = url.utf8.count <= 11_000_000 && URL(string: url).map(allowsImageURL) == true
            if !allowed { url = "" }
        }
        return AIEAttachmentData(
            id: attachment.id ?? partID,
            name: attachment.name ?? (image ? "Image" : "Attachment"),
            mediaType: mediaType,
            url: url.isEmpty ? nil : url,
            sizeBytes: attachment.sizeBytes.map { Int(clamping: $0) },
            state: attachment.state,
            progress: attachment.progress,
            errorText: attachment.errorText
        )
    }

    // MARK: Text

    static func fencedCode(_ code: String, language: String?) -> String {
        var longest = 0
        var run = 0
        for character in code {
            run = character == "`" ? run + 1 : 0
            longest = max(longest, run)
        }
        let fence = String(repeating: "`", count: max(3, longest + 1))
        let info = (language ?? "").filter { $0 != "`" && !$0.isWhitespace }
        // "\r\n" is one Character, so drop the last scalar, not the last Character.
        var body = code.unicodeScalars
        if body.last == "\n" { body.removeLast() }
        return "\(fence)\(info)\n\(String(body))\n\(fence)"
    }

    private static func rewriteCitations(_ text: String, aliases: [String: String]) -> String {
        // encodeURIComponent's unreserved set.
        let unreserved = CharacterSet(
            charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.!~*'()"
        )
        return text.replacing(#/(\]\(\s*<?aiux-cite:)([^)\s>]+)/#) { match in
            guard let kept = aliases[String(match.output.2)],
                  let encoded = kept.addingPercentEncoding(withAllowedCharacters: unreserved)
            else { return String(match.output.0) }
            return String(match.output.1) + encoded
        }
    }
}

// MARK: - URL allowlists for agent-supplied data (plan §23)

private func aiuxAllowedURL(_ url: String, prefixes: [String]) -> String {
    let trimmed = url.trimmingCharacters(in: .whitespacesAndNewlines)
    let lower = trimmed.lowercased()
    return prefixes.contains { lower.hasPrefix($0) } ? trimmed : ""
}

/// Drops non-web and script-capable schemes (`javascript:`, `data:`, ...).
func aiuxSafeURL(_ url: String) -> String {
    aiuxAllowedURL(url, prefixes: ["aiux:", "http:", "https:", "mailto:", "tel:", "#", "/", "./", "../"])
}

/// Image sources: web and `aiux:` URIs, relative paths and `data:image/`.
func aiuxSafeImageSource(_ url: String) -> String {
    aiuxAllowedURL(url, prefixes: ["aiux:", "data:image/", "http:", "https:", "#", "/", "./", "../"])
}

// MARK: - JSON and events

extension AIEJSONValue {
    /// Integers past Double's exact range become strings, so they display unchanged.
    init(aiux value: AIUXJSONValue) {
        let exact: Int64 = 9_007_199_254_740_992
        switch value {
        case .string(let s): self = .string(s)
        case .int(let i): self = (-exact...exact).contains(i) ? .number(Double(i)) : .string(String(i))
        case .uint(let u): self = u <= UInt64(exact) ? .number(Double(u)) : .string(String(u))
        case .number(let n): self = .number(n)
        case .bool(let b): self = .bool(b)
        case .array(let a): self = .array(a.map(AIEJSONValue.init(aiux:)))
        case .object(let o): self = .object(o.mapValues(AIEJSONValue.init(aiux:)))
        case .null: self = .null
        }
    }
}

extension AIUXJSONValue {
    init(element value: AIEJSONValue) {
        switch value {
        case .null: self = .null
        case .bool(let b): self = .bool(b)
        case .number(let n): self = Int64(exactly: n).map(AIUXJSONValue.int) ?? .number(n)
        case .string(let s): self = .string(s)
        case .array(let a): self = .array(a.map(AIUXJSONValue.init(element:)))
        case .object(let o): self = .object(o.mapValues(AIUXJSONValue.init(element:)))
        }
    }
}

extension AIUXAction {
    /// An element event as a host action. `aiux.attachment.open` also carries
    /// the attachment's `uri` and `name`, which the element does not know.
    init(event: AIEEvent, snapshot: AIUXSnapshot) {
        var payload = event.payload.mapValues(AIUXJSONValue.init(element:))
        if event.action == AIUXAction.attachmentOpen, let id = payload["attachmentId"]?.stringValue {
            for part in snapshot.messages.flatMap(\.parts) {
                switch part {
                case .image(let partID, let attachment), .attachment(let partID, let attachment):
                    guard (attachment.id ?? partID) == id else { continue }
                    if let uri = attachment.uri { payload["uri"] = .string(uri) }
                    if let name = attachment.name { payload["name"] = .string(name) }
                default:
                    continue
                }
                break
            }
        }
        self.init(id: event.action, payload: payload)
    }
}
