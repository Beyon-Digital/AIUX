import SwiftUI
#if canImport(AIUXElements)
import AIUXElements
#endif

// MARK: - Tool status (plan §8)
//
// `AIToolStatus` renders a session `Tool` record with the tool element, plus
// its progress while it runs. An approval for the tool (from the render model)
// is shown as part of it. It is display-only — tools are executed by the
// host/agent, never by the renderer.

/// One tool invocation: running -> completed / failed / awaiting approval.
public struct AIToolStatus: View {
    @Environment(\.aiuxRenderModel) private var model

    public let tool: AIUXTool

    public init(tool: AIUXTool) {
        self.tool = tool
    }

    public var body: some View {
        let chat = AIUXChatModel.single(tool, in: model.snapshot)
        VStack(alignment: .leading, spacing: AIESpace.s2) {
            ForEach(chat.activity, id: \.aiuxKey) { part in
                AIUXElementPartView(part: part, model: chat)
            }
        }
    }
}
