import SwiftUI

// MARK: - Presentation

/// The approval as a prompt while pending, or as one trace line once answered.
public struct AIEConfirmationPresentation: Equatable, Sendable {
    /// Waiting for an answer: draw the prompt with Approve and Deny.
    public var isPending: Bool
    /// The approval title while pending; "Approved" or "Denied" once answered.
    public var title: String
    /// Shown under the title while pending, after the tool's name.
    public var description: String?
    /// Shown above the buttons while pending.
    public var input: AIEJSONValue?
    /// Only meaningful once answered. Picks the check or cross icon.
    public var approved: Bool
    /// Only meaningful once answered. Running while approved output has not arrived.
    public var status: AIETraceStatus

    public init(data: AIEConfirmationData) {
        // Matches the web twin: a missing `approved` counts as approved.
        let approved = data.approved != false
        switch data.state {
        case .approvalResponded:
            isPending = false
            title = Self.resolvedTitle(data, fallback: approved ? "Approved" : "Denied")
            self.approved = approved
            status = approved ? .running : .done
        case .outputAvailable:
            isPending = false
            title = Self.resolvedTitle(data, fallback: approved ? "Approved" : "Denied")
            self.approved = approved
            status = .done
        case .outputDenied:
            isPending = false
            title = Self.resolvedTitle(data, fallback: "Denied")
            self.approved = false
            status = .done
        case .approvalRequested:
            isPending = true
            title = data.title
            self.approved = approved
            status = .done
        }
        if data.state == .approvalRequested {
            description = AIEToolPresentation.approvalDescription(
                toolName: data.toolName, description: data.description)
            input = data.input
        }
    }

    /// "<label>: <title>", where the label is `resolvedLabel` or the given default.
    private static func resolvedTitle(_ data: AIEConfirmationData, fallback: String) -> String {
        let label = data.resolvedLabel ?? fallback
        return data.title.isEmpty ? label : "\(label): \(data.title)"
    }
}

// MARK: - Data view

/// An approval request as Approve / Deny, or a resolved approval as one trace line.
///
///     AIEConfirmationView(data: data) { event in send(event) }
public struct AIEConfirmationView: View {
    private let data: AIEConfirmationData
    private let onEvent: AIEEventHandler

    public init(data: AIEConfirmationData, onEvent: @escaping AIEEventHandler = { _ in }) {
        self.data = data
        self.onEvent = onEvent
    }

    public var body: some View {
        // Local state never carries over to another approval.
        AIEConfirmationStateView(data: data, onEvent: onEvent)
            .id(data.id)
    }
}

private struct AIEConfirmationStateView: View {
    let data: AIEConfirmationData
    let onEvent: AIEEventHandler

    @State private var approvals = AIEToolApprovalState()

    var body: some View {
        let presentation = AIEConfirmationPresentation(data: data)
        // The stack outlives the prompt, so the haptic still plays when the host
        // moves the approval on as soon as it receives the event.
        VStack(alignment: .leading, spacing: 0) {
            if presentation.isPending {
                AIEToolApproval(
                    title: presentation.title,
                    description: presentation.description,
                    input: presentation.input,
                    isResolved: approvals.isResolved(data.id)
                ) { decision in
                    if let event = approvals.resolve(data.id, decision) { onEvent(event) }
                }
            } else {
                AIETraceLine(status: presentation.status, title: presentation.title) {
                    AIEIcon(presentation.approved ? .circleCheck : .circleX)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .aieConfirmHaptic(trigger: approvals.approvedCount)
    }
}
