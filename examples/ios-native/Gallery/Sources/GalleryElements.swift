import AIUXElements
import SwiftUI

/// The elements, by the id used in `design/fixtures/elements` and `-element`.
enum GalleryElement: String, CaseIterable, Identifiable, Hashable {
    case chainOfThought = "chain-of-thought"
    case chat
    case checkpoint
    case confirmation
    case context
    case fileTree = "file-tree"
    case inlineCitation = "inline-citation"
    case message
    case modelSelector = "model-selector"
    case plan
    case promptInput = "prompt-input"
    case queue
    case reasoning
    case sources
    case stackTrace = "stack-trace"
    case subagent
    case suggestion
    case task
    case terminal
    case testResults = "test-results"
    case tool

    var id: String { rawValue }

    var title: String { GalleryFixtures.caption(rawValue.replacingOccurrences(of: "-", with: " ")) }

    /// One view per fixture case. Chat is full screen and has none here.
    func cases() throws -> [GalleryCase] {
        switch self {
        case .chat: []
        case .chainOfThought: try make(AIEChainOfThoughtData.self) { data, _ in AIEChainOfThoughtView(data: data) }
        case .checkpoint: try make(AIECheckpointData.self) { AIECheckpointView(data: $0, onEvent: $1) }
        case .confirmation: try make(AIEConfirmationData.self) { AIEConfirmationView(data: $0, onEvent: $1) }
        case .context: try make(AIEContextData.self) { data, _ in AIEContextView(data: data) }
        case .fileTree: try make(AIEFileTreeData.self) { AIEFileTreeView(data: $0, onEvent: $1) }
        case .inlineCitation: try make(AIEInlineCitationData.self) { AIEInlineCitationView(data: $0, onEvent: $1) }
        case .message: try make(AIEMessageData.self) { AIEMessageView(data: $0, onEvent: $1) }
        case .modelSelector: try make(AIEModelSelectorData.self) { AIEModelSelectorView(data: $0, onEvent: $1) }
        case .plan: try make(AIEPlanData.self) { AIEPlanView(data: $0, onEvent: $1) }
        case .promptInput:
            try make(AIEPromptInputData.self) { data, onEvent in
                // `onEvent` already logs `aiux.composer.attach`.
                AIEPromptInputView(data: data, onEvent: onEvent)
            }
        case .queue: try make(AIEQueueData.self) { AIEQueueView(data: $0, onEvent: $1) }
        case .reasoning: try make(AIEReasoningData.self) { AIEReasoningView(data: $0, onEvent: $1) }
        case .sources: try make(AIESourcesData.self) { AIESourcesView(data: $0, onEvent: $1) }
        case .stackTrace: try make(AIEStackTraceData.self) { AIEStackTraceView(data: $0, onEvent: $1) }
        case .subagent: try make(AIESubagentData.self) { AIESubagentView(data: $0, onEvent: $1) }
        case .suggestion: try make(AIESuggestionData.self) { AIESuggestionView(data: $0, onEvent: $1) }
        case .task: try make(AIETaskData.self) { AIETaskView(data: $0, onEvent: $1) }
        case .terminal: try make(AIETerminalData.self) { AIETerminalView(data: $0, onEvent: $1) }
        case .testResults: try make(AIETestResultsData.self) { AIETestResultsView(data: $0, onEvent: $1) }
        case .tool: try make(AIEToolData.self) { AIEToolView(data: $0, onEvent: $1) }
        }
    }

    private func make<Value: Decodable, Content: View>(
        _ type: Value.Type,
        @ViewBuilder content: @escaping (Value, @escaping AIEEventHandler) -> Content
    ) throws -> [GalleryCase] {
        try GalleryFixtures.load(rawValue, of: type).map { item in
            GalleryCase(name: item.name) { onEvent in AnyView(content(item.data, onEvent)) }
        }
    }
}

struct GalleryCase: Identifiable {
    let name: String
    let view: (@escaping AIEEventHandler) -> AnyView

    var id: String { name }
}

/// The shared fixtures, copied into the bundle as the `elements` folder.
enum GalleryFixtures {
    private struct File<Value: Decodable>: Decodable {
        struct Entry: Decodable {
            let name: String
            let data: Value
        }
        let cases: [Entry]
    }

    static func load<Value: Decodable>(
        _ element: String,
        of type: Value.Type
    ) throws -> [(name: String, data: Value)] {
        guard let url = Bundle.main.url(
            forResource: element, withExtension: "json", subdirectory: "elements"
        ) else { throw CocoaError(.fileNoSuchFile) }
        return try JSONDecoder().decode(File<Value>.self, from: Data(contentsOf: url))
            .cases.map { ($0.name, $0.data) }
    }

    /// Sentence case.
    static func caption(_ name: String) -> String {
        name.prefix(1).uppercased() + name.dropFirst()
    }
}
