import SwiftUI
#if canImport(AIUXElements)
import AIUXElements
#endif

// MARK: - Approval (plan §23)
//
// `AIApproval` renders an approval request with the confirmation element:
// Approve / Deny while requested, one resolved line afterwards. A press emits
// `aiux.approval.resolve` `{approvalId, decision}`; the renderer NEVER executes
// or auto-resolves anything.

/// An approval prompt. Actionable only while `requested`.
public struct AIApproval: View {
    @Environment(\.aiuxRenderModel) private var model

    public let approval: AIUXApproval

    private let events = AIUXElementEvents()

    public init(approval: AIUXApproval) {
        self.approval = approval
    }

    public var body: some View {
        if case .confirmation(let data) = AIUXChatMapper(snapshot: model.snapshot).confirmation(approval) {
            AIEConfirmationView(data: data, onEvent: events.handler)
        }
    }
}
