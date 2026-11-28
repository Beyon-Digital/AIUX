import SwiftUI

/// SPEC size: input and output blocks scroll past this height.
private let aieToolCodeMaxHeight: CGFloat = 256

// MARK: - Presentation

/// Title and trace status for a tool call. `data.title` replaces the derived title.
public struct AIEToolPresentation: Equatable, Sendable {
    public var title: String
    /// `.done` once the call has settled, and while it waits for approval.
    public var status: AIETraceStatus
    /// Output or error text exists, so the line opens to show detail.
    public var hasResult: Bool
    /// While waiting for approval: the tool's name, then the approval's description.
    public var approvalDescription: String?

    public init(data: AIEToolData) {
        let name = data.name
        switch data.state {
        case .approvalRequested:
            title = data.approval?.title ?? data.title ?? "Run \(name)?"
            status = .done
        case .approvalResponded:
            title = data.title ?? "Running \(name)"
            status = .running
        case .outputAvailable:
            title = data.title ?? "Ran \(name)"
            status = .done
        case .outputError:
            title = data.title ?? "Failed to run \(name)"
            status = .error
        case .outputDenied:
            title = data.title ?? "Denied \(name)"
            status = .done
        case .inputStreaming, .inputAvailable:
            // A call still waiting for output when the chat stops has failed.
            let failed = data.streaming == false
            title = data.title ?? (failed ? "Failed to run \(name)" : "Running \(name)")
            status = failed ? .error : .running
        }
        hasResult = (data.output ?? .null) != .null || !(data.errorText ?? "").isEmpty
        if data.state == .approvalRequested {
            approvalDescription = Self.approvalDescription(
                toolName: name, description: data.approval?.description)
        }
    }

    /// "Tool: <name>" and the description, on their own lines; nil when both are missing.
    static func approvalDescription(toolName: String?, description: String?) -> String? {
        let lines = [toolName.map { "Tool: \($0)" }, description]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
        return lines.isEmpty ? nil : lines.joined(separator: "\n")
    }
}

// MARK: - Approval state

/// Raw values are the `decision` payload of `aiux.approval.resolve`.
public enum AIEToolDecision: String, Sendable {
    case approved, rejected
}

/// Remembers answered approvals, so each one emits a single event.
public struct AIEToolApprovalState: Equatable, Sendable {
    private var decisions: [String: AIEToolDecision] = [:]

    public init() {}

    /// Grows only on approve; drives the confirm haptic.
    public var approvedCount: Int { decisions.values.filter { $0 == .approved }.count }

    public func isResolved(_ approvalID: String) -> Bool { decisions[approvalID] != nil }

    /// The event to emit, or nil if this approval was already answered.
    public mutating func resolve(_ approvalID: String, _ decision: AIEToolDecision) -> AIEEvent? {
        guard !isResolved(approvalID) else { return nil }
        decisions[approvalID] = decision
        return AIEEvent("aiux.approval.resolve", [
            "approvalId": .string(approvalID),
            "decision": .string(decision.rawValue),
        ])
    }
}

// MARK: - Slots

/// A tool call as a trace line. With `collapsible` it opens to show `content`.
///
///     AIETool(title: "Ran ls", collapsible: true) {
///         AIEToolOutput(output: .string("README.md"))
///     }
public struct AIETool<Content: View>: View {
    private let title: String
    private let status: AIETraceStatus
    private let collapsible: Bool
    private let autoOpen: Bool
    private let content: Content

    /// `autoOpen` applies until the reader toggles; their choice wins afterwards.
    public init(
        title: String,
        status: AIETraceStatus = .done,
        collapsible: Bool = false,
        autoOpen: Bool = false,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.status = status
        self.collapsible = collapsible
        self.autoOpen = autoOpen
        self.content = content()
    }

    public var body: some View {
        if collapsible {
            AIETraceCollapsible(automaticOpen: autoOpen, status: status, icon: .terminal, title: title) {
                content
            }
        } else {
            AIETraceLine(status: status, icon: .terminal, title: title)
        }
    }
}

/// One labelled, copyable block. Strings show as text, everything else as JSON.
private struct AIEToolCode: View {
    let title: String
    let value: AIEJSONValue
    var destructive = false

    var body: some View {
        let language = if case .string = value { "text" } else { "json" }
        AIECodeBlock(
            code: value.displayString,
            language: language,
            title: title,
            wrap: true,
            size: .sm,
            destructive: destructive,
            maxHeight: aieToolCodeMaxHeight
        )
        // Names the group, so each block's copy button has context.
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }
}

/// The input block. Renders nothing without an input.
public struct AIEToolInput: View {
    private let input: AIEJSONValue?

    public init(input: AIEJSONValue?) {
        self.input = input
    }

    public var body: some View {
        if let input, input != .null {
            AIEToolCode(title: "Input", value: input)
        }
    }
}

/// The output block, then the error block. Renders nothing when there is neither.
public struct AIEToolOutput: View {
    private let output: AIEJSONValue?
    private let errorText: String?

    public init(output: AIEJSONValue? = nil, errorText: String? = nil) {
        self.output = output
        self.errorText = errorText
    }

    public var body: some View {
        if let output, output != .null {
            AIEToolCode(title: "Output", value: output)
        }
        if let errorText, !errorText.isEmpty {
            AIEToolCode(title: "Error", value: .string(errorText), destructive: true)
        }
    }
}

/// Asks the reader to approve or deny a call, showing `input` above the buttons.
/// The caller owns `isResolved`.
public struct AIEToolApproval: View {
    private let title: String
    private let description: String?
    private let input: AIEJSONValue?
    private let isResolved: Bool
    private let onDecision: (AIEToolDecision) -> Void

    public init(
        title: String,
        description: String? = nil,
        input: AIEJSONValue? = nil,
        isResolved: Bool = false,
        onDecision: @escaping (AIEToolDecision) -> Void
    ) {
        self.title = title
        self.description = description
        self.input = input
        self.isResolved = isResolved
        self.onDecision = onDecision
    }

    public var body: some View {
        AIEItem(title: title, description: description, icon: .terminal) {
            HStack(spacing: AIESpace.s2) {
                Button("Deny") { onDecision(.rejected) }
                    .buttonStyle(.aie(.outline, size: .sm))
                Button("Approve") { onDecision(.approved) }
                    .buttonStyle(.aie(.primary, size: .sm))
            }
            .disabled(isResolved)
        }
        .detail((input ?? .null) == .null ? nil : AnyView(AIEToolInput(input: input)))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }
}

// MARK: - Data view

/// A tool call drawn from data.
public struct AIEToolView: View {
    private let data: AIEToolData
    private let onEvent: AIEEventHandler

    public init(data: AIEToolData, onEvent: @escaping AIEEventHandler = { _ in }) {
        self.data = data
        self.onEvent = onEvent
    }

    public var body: some View {
        // Local state never carries over to another call.
        AIEToolStateView(data: data, onEvent: onEvent)
            .id(data.id)
    }
}

private struct AIEToolStateView: View {
    let data: AIEToolData
    let onEvent: AIEEventHandler

    @State private var approvals = AIEToolApprovalState()

    var body: some View {
        let presentation = AIEToolPresentation(data: data)
        // The stack outlives the approval row, so the haptic still plays when
        // the host moves the call on as soon as it receives the event.
        VStack(alignment: .leading, spacing: 0) {
            if data.state == .approvalRequested {
                let approvalID = data.approval?.id ?? data.id
                AIEToolApproval(
                    title: presentation.title,
                    description: presentation.approvalDescription,
                    input: data.input,
                    isResolved: approvals.isResolved(approvalID)
                ) { decision in
                    if let event = approvals.resolve(approvalID, decision) { onEvent(event) }
                }
            } else {
                AIETool(
                    title: presentation.title,
                    status: presentation.status,
                    collapsible: presentation.hasResult,
                    autoOpen: data.defaultOpen ?? false
                ) {
                    AIEToolInput(input: data.input)
                    AIEToolOutput(output: data.output, errorText: data.errorText)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .aieConfirmHaptic(trigger: approvals.approvedCount)
    }
}
