import Foundation
#if canImport(AIUXElements)
import AIUXElements
#endif

/// The footer actions a host offers under messages. A conversation shows none
/// unless the host asks. Only messages with words that have finished arriving
/// get them; each press reports an `aiux.message.*` action.
public struct AIUXMessageActions: Equatable, Sendable {
    public var assistant: [AIEMessageAction]
    /// Used instead of `assistant` on the last assistant message.
    public var latestAssistant: [AIEMessageAction]?
    public var user: [AIEMessageAction]
    /// Used instead of `user` on the last user message.
    public var latestUser: [AIEMessageAction]?
    /// What the reader already thought of a message, by message id.
    public var feedback: [String: AIEFeedback]

    public init(
        assistant: [AIEMessageAction] = [],
        latestAssistant: [AIEMessageAction]? = nil,
        user: [AIEMessageAction] = [],
        latestUser: [AIEMessageAction]? = nil,
        feedback: [String: AIEFeedback] = [:]
    ) {
        self.assistant = assistant
        self.latestAssistant = latestAssistant
        self.user = user
        self.latestUser = latestUser
        self.feedback = feedback
    }

    /// The same offer as a JSON object. Unknown words are left out; nil for
    /// anything that is not an object.
    public init?(json: String) {
        guard let root = try? JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any]
        else { return nil }
        func actions(_ key: String) -> [AIEMessageAction]? {
            (root[key] as? [String])?.compactMap(AIEMessageAction.init(rawValue:))
        }
        let thoughts = (root["feedback"] as? [String: String]) ?? [:]
        self.init(
            assistant: actions("assistant") ?? [],
            latestAssistant: actions("latestAssistant"),
            user: actions("user") ?? [],
            latestUser: actions("latestUser"),
            feedback: thoughts.compactMapValues(AIEFeedback.init(rawValue:))
        )
    }

    func apply(to model: inout AIUXChatModel) {
        let messages = model.chat.messages
        let lastAssistant = messages.lastIndex { $0.role == .assistant }
        let lastUser = messages.lastIndex { $0.role == .user }
        for index in messages.indices {
            let message = messages[index]
            let offered: [AIEMessageAction]
            switch message.role {
            case .assistant:
                offered = (index == lastAssistant ? latestAssistant : nil) ?? assistant
            case .user:
                offered = (index == lastUser ? latestUser : nil) ?? user
            case .system:
                continue
            }
            let hasWords = (message.parts ?? []).contains { part in
                if case .text(_, let text) = part { return !text.isEmpty }
                return false
            }
            guard hasWords, message.streaming != true else { continue }
            model.chat.messages[index].actions = offered.isEmpty ? nil : offered
            model.chat.messages[index].feedback = feedback[message.id]
        }
    }
}
