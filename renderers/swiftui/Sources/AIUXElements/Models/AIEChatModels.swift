import Foundation

/// One part of a chat message, decoded by its `type` key.
/// Parts with a `type` this version does not know decode to `.unsupported`.
public enum AIEChatPartData: Codable, Hashable, Sendable {
    case text(id: String, text: String)
    case reasoning(id: String, data: AIEReasoningData)
    case tool(AIEToolData)
    case chainOfThought(id: String, data: AIEChainOfThoughtData)
    case checkpoint(AIECheckpointData)
    case confirmation(AIEConfirmationData)
    case context(id: String, data: AIEContextData)
    case fileTree(id: String, data: AIEFileTreeData)
    case inlineCitation(id: String, data: AIEInlineCitationData)
    case plan(id: String, data: AIEPlanData)
    case queue(id: String, data: AIEQueueData)
    case sources(id: String, data: AIESourcesData)
    case stackTrace(id: String, data: AIEStackTraceData)
    case subagent(id: String, data: AIESubagentData)
    case suggestion(id: String, data: AIESuggestionData)
    case task(id: String, data: AIETaskData)
    case terminal(id: String, data: AIETerminalData)
    case testResults(id: String, data: AIETestResultsData)
    case unsupported(type: String)

    private enum CodingKeys: String, CodingKey {
        case type, id, text
    }

    private struct TextBody: Codable, Hashable {
        var text: String
    }

    public init(from decoder: Decoder) throws {
        let keys = try decoder.container(keyedBy: CodingKeys.self)
        let type = try keys.decode(String.self, forKey: .type)
        // Payload structs ignore the `type` key and read the rest of the same object.
        switch type {
        case "text":
            self = .text(id: try keys.decode(String.self, forKey: .id), text: try keys.decode(String.self, forKey: .text))
        case "reasoning":
            self = .reasoning(id: try keys.decode(String.self, forKey: .id), data: try AIEReasoningData(from: decoder))
        case "tool":
            self = .tool(try AIEToolData(from: decoder))
        case "chain-of-thought":
            self = .chainOfThought(id: try keys.decode(String.self, forKey: .id), data: try AIEChainOfThoughtData(from: decoder))
        case "checkpoint":
            self = .checkpoint(try AIECheckpointData(from: decoder))
        case "confirmation":
            self = .confirmation(try AIEConfirmationData(from: decoder))
        case "context":
            self = .context(id: try keys.decode(String.self, forKey: .id), data: try AIEContextData(from: decoder))
        case "file-tree":
            self = .fileTree(id: try keys.decode(String.self, forKey: .id), data: try AIEFileTreeData(from: decoder))
        case "inline-citation":
            self = .inlineCitation(id: try keys.decode(String.self, forKey: .id), data: try AIEInlineCitationData(from: decoder))
        case "plan":
            self = .plan(id: try keys.decode(String.self, forKey: .id), data: try AIEPlanData(from: decoder))
        case "queue":
            self = .queue(id: try keys.decode(String.self, forKey: .id), data: try AIEQueueData(from: decoder))
        case "sources":
            self = .sources(id: try keys.decode(String.self, forKey: .id), data: try AIESourcesData(from: decoder))
        case "stack-trace":
            self = .stackTrace(id: try keys.decode(String.self, forKey: .id), data: try AIEStackTraceData(from: decoder))
        case "subagent":
            self = .subagent(id: try keys.decode(String.self, forKey: .id), data: try AIESubagentData(from: decoder))
        case "suggestion":
            self = .suggestion(id: try keys.decode(String.self, forKey: .id), data: try AIESuggestionData(from: decoder))
        case "task":
            self = .task(id: try keys.decode(String.self, forKey: .id), data: try AIETaskData(from: decoder))
        case "terminal":
            self = .terminal(id: try keys.decode(String.self, forKey: .id), data: try AIETerminalData(from: decoder))
        case "test-results":
            self = .testResults(id: try keys.decode(String.self, forKey: .id), data: try AIETestResultsData(from: decoder))
        default:
            self = .unsupported(type: type)
        }
    }

    public func encode(to encoder: Encoder) throws {
        let fields: [String: AIEJSONValue]
        switch self {
        case .text(let id, let text):
            fields = try Self.flatten(TextBody(text: text), type: "text", id: id)
        case .reasoning(let id, let data):
            fields = try Self.flatten(data, type: "reasoning", id: id)
        case .tool(let data):
            fields = try Self.flatten(data, type: "tool", id: nil)
        case .chainOfThought(let id, let data):
            fields = try Self.flatten(data, type: "chain-of-thought", id: id)
        case .checkpoint(let data):
            fields = try Self.flatten(data, type: "checkpoint", id: nil)
        case .confirmation(let data):
            fields = try Self.flatten(data, type: "confirmation", id: nil)
        case .context(let id, let data):
            fields = try Self.flatten(data, type: "context", id: id)
        case .fileTree(let id, let data):
            fields = try Self.flatten(data, type: "file-tree", id: id)
        case .inlineCitation(let id, let data):
            fields = try Self.flatten(data, type: "inline-citation", id: id)
        case .plan(let id, let data):
            fields = try Self.flatten(data, type: "plan", id: id)
        case .queue(let id, let data):
            fields = try Self.flatten(data, type: "queue", id: id)
        case .sources(let id, let data):
            fields = try Self.flatten(data, type: "sources", id: id)
        case .stackTrace(let id, let data):
            fields = try Self.flatten(data, type: "stack-trace", id: id)
        case .subagent(let id, let data):
            fields = try Self.flatten(data, type: "subagent", id: id)
        case .suggestion(let id, let data):
            fields = try Self.flatten(data, type: "suggestion", id: id)
        case .task(let id, let data):
            fields = try Self.flatten(data, type: "task", id: id)
        case .terminal(let id, let data):
            fields = try Self.flatten(data, type: "terminal", id: id)
        case .testResults(let id, let data):
            fields = try Self.flatten(data, type: "test-results", id: id)
        case .unsupported(let type):
            fields = ["type": .string(type)]
        }
        var container = encoder.singleValueContainer()
        try container.encode(fields)
    }

    /// Encodes a payload as a flat object and adds the `type` and optional `id` keys.
    private static func flatten<T: Encodable>(_ body: T, type: String, id: String?) throws -> [String: AIEJSONValue] {
        let encoded = try JSONEncoder().encode(body)
        var fields = try JSONDecoder().decode([String: AIEJSONValue].self, from: encoded)
        fields["type"] = .string(type)
        if let id {
            fields["id"] = .string(id)
        }
        return fields
    }
}

/// A message inside a chat.
public struct AIEChatData: Codable, Hashable, Sendable {
    public var messages: [AIEChatMessageData]
    public var input: AIEPromptInputData?
    public var status: AIEChatStatus?
    public var emptyTitle: String?
    public var emptyDescription: String?

    private enum CodingKeys: String, CodingKey {
        case messages, input, status, emptyTitle, emptyDescription
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        messages = try c.aieArray(AIEChatMessageData.self, forKey: .messages)
        input = try c.decodeIfPresent(AIEPromptInputData.self, forKey: .input)
        status = try c.decodeIfPresent(AIEChatStatus.self, forKey: .status)
        emptyTitle = try c.decodeIfPresent(String.self, forKey: .emptyTitle)
        emptyDescription = try c.decodeIfPresent(String.self, forKey: .emptyDescription)
    }

    public init(
        messages: [AIEChatMessageData] = [],
        input: AIEPromptInputData? = nil,
        status: AIEChatStatus? = nil,
        emptyTitle: String? = nil,
        emptyDescription: String? = nil
    ) {
        self.messages = messages
        self.input = input
        self.status = status
        self.emptyTitle = emptyTitle
        self.emptyDescription = emptyDescription
    }
}
