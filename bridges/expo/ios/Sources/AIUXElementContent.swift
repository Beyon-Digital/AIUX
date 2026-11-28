import Foundation
import SwiftUI
#if canImport(AIUXElements)
import AIUXElements
#endif

/// The one switch from element id to `AIE<Name>Data` and `AIE<Name>View`.
/// Ids come from `design/elements.json`; a test keeps this list complete.
struct AIUXElementContent: View {
    let element: String
    let propsJson: String
    let onEvent: AIEEventHandler

    var body: some View {
        switch element {
        case "chain-of-thought":
            decoded(AIEChainOfThoughtData.self) { AIEChainOfThoughtView(data: $0) }
        case "chat":
            decoded(AIEChatData.self) { AIEChatView(data: $0, onEvent: onEvent, onAttach: nil) }
        case "checkpoint":
            decoded(AIECheckpointData.self) { AIECheckpointView(data: $0, onEvent: onEvent) }
        case "confirmation":
            decoded(AIEConfirmationData.self) { AIEConfirmationView(data: $0, onEvent: onEvent) }
        case "context":
            decoded(AIEContextData.self) { AIEContextView(data: $0) }
        case "file-tree":
            decoded(AIEFileTreeData.self) { AIEFileTreeView(data: $0, onEvent: onEvent) }
        case "inline-citation":
            decoded(AIEInlineCitationData.self) { AIEInlineCitationView(data: $0, onEvent: onEvent) }
        case "message":
            decoded(AIEMessageData.self) { AIEMessageView(data: $0, onEvent: onEvent) }
        case "model-selector":
            decoded(AIEModelSelectorData.self) { AIEModelSelectorView(data: $0, onEvent: onEvent) }
        case "plan":
            decoded(AIEPlanData.self) { AIEPlanView(data: $0, onEvent: onEvent) }
        case "prompt-input":
            decoded(AIEPromptInputData.self) { AIEPromptInputView(data: $0, onEvent: onEvent) }
        case "queue":
            decoded(AIEQueueData.self) { AIEQueueView(data: $0, onEvent: onEvent) }
        case "reasoning":
            decoded(AIEReasoningData.self) { AIEReasoningView(data: $0, onEvent: onEvent) }
        case "sources":
            decoded(AIESourcesData.self) { AIESourcesView(data: $0, onEvent: onEvent) }
        case "stack-trace":
            decoded(AIEStackTraceData.self) { AIEStackTraceView(data: $0, onEvent: onEvent) }
        case "subagent":
            decoded(AIESubagentData.self) { AIESubagentView(data: $0, onEvent: onEvent) }
        case "suggestion":
            decoded(AIESuggestionData.self) { AIESuggestionView(data: $0, onEvent: onEvent) }
        case "task":
            decoded(AIETaskData.self) { AIETaskView(data: $0, onEvent: onEvent) }
        case "terminal":
            decoded(AIETerminalData.self) { AIETerminalView(data: $0, onEvent: onEvent) }
        case "test-results":
            decoded(AIETestResultsData.self) { AIETestResultsView(data: $0, onEvent: onEvent) }
        case "tool":
            decoded(AIEToolData.self) { AIEToolView(data: $0, onEvent: onEvent) }
        default:
            EmptyView()
        }
    }

    /// Unreadable data draws nothing and is logged.
    @ViewBuilder
    private func decoded<Model: Decodable, Content: View>(
        _ type: Model.Type,
        @ViewBuilder content: (Model) -> Content
    ) -> some View {
        switch Result(catching: { try JSONDecoder().decode(type, from: Data(propsJson.utf8)) }) {
        case .success(let model):
            content(model)
        case .failure(let error):
            let _ = NSLog("AIUXElement %@: invalid data: %@", element, String(describing: error))
            EmptyView()
        }
    }
}
