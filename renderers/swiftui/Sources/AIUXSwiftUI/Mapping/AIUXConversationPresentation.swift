#if canImport(AIUXElements)
import AIUXElements
#endif

// MARK: - Conversation presentation (design/elements/SPEC.md, "chat")

/// One row of the message list.
struct AIUXConversationRow: Identifiable, Equatable {
    enum ID: Hashable, Sendable {
        case message(String)
        case thinking
        case activity
    }

    enum Content: Equatable {
        case message(AIEChatMessageData, thinking: Bool)
        /// A reply that has started before its message exists.
        case thinking
        case activity([AIEChatPartData])
    }

    var id: ID
    var content: Content

    /// The user's message is where the scroller settles.
    var isAnchor: Bool {
        if case .message(let message, _) = content { return message.role == .user }
        return false
    }
}

/// What the conversation shows for one mapped snapshot.
struct AIUXConversationPresentation: Equatable {
    var rows: [AIUXConversationRow] = []
    /// The latest message's suggestions, shown above the input.
    var suggestions: [AIESuggestionItemData] = []

    var isEmpty: Bool { rows.isEmpty }

    init(model: AIUXChatModel) {
        let messages = model.chat.messages
        let busy = model.chat.status == .submitted || model.chat.status == .streaming
        let last = messages.last
        let hasActivity = !model.activity.isEmpty

        suggestions = (last?.parts ?? []).flatMap { part in
            if case .suggestion(_, let data) = part { return data.suggestions }
            return []
        }

        var thinkingMessageID: String?
        if let last, last.role != .user, busy || last.streaming == true, last.errorText == nil,
           !(last.parts ?? []).contains(where: { Self.isVisible($0, in: model) }) {
            thinkingMessageID = last.id
        }

        for message in messages {
            let thinking = message.id == thinkingMessageID
            // A message with nothing to draw gets no row, so it leaves no gap.
            let drawn = (message.parts ?? []).contains { Self.isVisible($0, in: model) }
                || !(message.attachments ?? []).isEmpty
                || message.errorText != nil || message.header != nil || message.footer != nil
            if thinking || drawn {
                rows.append(AIUXConversationRow(
                    id: .message(message.id), content: .message(message, thinking: thinking)
                ))
            }
        }
        if busy, last == nil || last?.role == .user, !hasActivity {
            rows.append(AIUXConversationRow(id: .thinking, content: .thinking))
        }
        if hasActivity {
            rows.append(AIUXConversationRow(id: .activity, content: .activity(model.activity)))
        }
    }

    /// False for parts that draw nothing in the message list: empty content,
    /// and suggestions, which sit above the input instead.
    static func isVisible(_ part: AIEChatPartData, in model: AIUXChatModel) -> Bool {
        switch part {
        case .text(_, let text): !text.isEmpty
        case .reasoning(_, let data): AIEReasoningPresentation(data: data).isVisible
        case .sources(_, let data): !data.sources.isEmpty
        case .inlineCitation(_, let data): data.text?.isEmpty == false || !data.sources.isEmpty
        case .queue(_, let data): !data.items.isEmpty
        case .fileTree(_, let data): !data.entries.isEmpty
        case .suggestion: false
        case .unsupported: model.nativePart(for: part) != nil
        case .tool, .chainOfThought, .checkpoint, .confirmation, .context, .plan, .stackTrace,
             .subagent, .task, .terminal, .testResults: true
        }
    }
}

extension AIEChatPartData {
    /// Stable view identity, so the reader's open choices survive new parts.
    var aiuxKey: String {
        switch self {
        case .text(let id, _): "text:\(id)"
        case .reasoning(let id, _): "reasoning:\(id)"
        case .tool(let data): "tool:\(data.id)"
        case .chainOfThought(let id, _): "chain-of-thought:\(id)"
        case .checkpoint(let data): "checkpoint:\(data.id)"
        case .confirmation(let data): "confirmation:\(data.id)"
        case .context(let id, _): "context:\(id)"
        case .fileTree(let id, _): "file-tree:\(id)"
        case .inlineCitation(let id, _): "inline-citation:\(id)"
        case .plan(let id, _): "plan:\(id)"
        case .queue(let id, _): "queue:\(id)"
        case .sources(let id, _): "sources:\(id)"
        case .stackTrace(let id, _): "stack-trace:\(id)"
        case .subagent(let id, _): "subagent:\(id)"
        case .suggestion(let id, _): "suggestion:\(id)"
        case .task(let id, _): "task:\(id)"
        case .terminal(let id, _): "terminal:\(id)"
        case .testResults(let id, _): "test-results:\(id)"
        case .unsupported(let type): type
        }
    }
}
