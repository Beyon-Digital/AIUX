import SwiftUI
#if canImport(AIUXElements)
import AIUXElements
#endif

// MARK: - Element drawing
//
// Mapped parts drawn by their elements. Every element event leaves through the
// `aiuxAction` environment; native parts keep the protocol views.

/// Reports element events to the host's action handler.
struct AIUXElementEvents: DynamicProperty {
    @Environment(\.aiuxAction) private var emit
    @Environment(\.aiuxRenderModel) private var model

    var handler: AIEEventHandler {
        let emit = emit
        let snapshot = model.snapshot
        return { emit(AIUXAction(event: $0, snapshot: snapshot)) }
    }

    /// Events from a message's part also carry the message and part ids.
    func handler(for part: AIEChatPartData, in messageID: String?) -> AIEEventHandler {
        let handler = handler
        guard let messageID, let partID = part.aieChatPartID else { return handler }
        return { handler($0.aieFrom(messageID: messageID, partID: partID)) }
    }
}

/// A message body: attachments, parts in order, the thinking line and errors.
/// A message's note and the actions offered under it.
struct AIUXMessageFooter: View {
    let message: AIEChatMessageData
    let onEvent: AIEEventHandler

    @State private var copy = AIEMessageCopyState()

    var body: some View {
        let presentation = AIEChatMessagePresentation(message: message)
        let actions = AIEMessagePresentation(data: presentation.data).actions
        HStack(spacing: AIESpace.s2) {
            if let note = message.footer, !note.isEmpty { Text(note) }
            if !actions.isEmpty {
                AIEMessageActions(
                    actions: actions,
                    feedback: message.feedback,
                    isCopied: copy.isCopied,
                    onAction: { perform($0, presentation) }
                )
                // The buttons' own padding already lines their icons up with the text.
                .padding(.horizontal, -AIESpace.s3)
            }
        }
        .task(id: copy.presses) {
            guard copy.isCopied else { return }
            try? await Task.sleep(for: .seconds(2))
            if !Task.isCancelled { copy.expire() }
        }
    }

    private func perform(_ action: AIEMessageAction, _ presentation: AIEChatMessagePresentation) {
        if action == .copy {
            AIEClipboard.copy(presentation.data.text)
            copy.copy()
            AccessibilityNotification.Announcement("Copied").post()
        }
        onEvent(presentation.event(for: action))
    }
}

struct AIUXMessageContent: View {
    let message: AIEChatMessageData
    let thinking: Bool
    let model: AIUXChatModel
    /// Nil when the message only wraps a part shown on its own.
    var messageID: String?

    private let events = AIUXElementEvents()

    private var isUser: Bool { message.role == .user }

    var body: some View {
        if message.footer != nil || !(message.actions ?? []).isEmpty {
            AIEMessageRow(
                align: isUser ? .end : .start,
                header: message.header,
                avatar: { EmptyView() },
                footer: { AIUXMessageFooter(message: message, onEvent: events.handler) },
                content: { column }
            )
        } else {
            AIEMessageRow(align: isUser ? .end : .start, header: message.header) { column }
        }
    }

    private var column: some View {
        let onEvent = events.handler
        let parts = message.parts ?? []
        let sources = parts.flatMap { part -> [AIESourceData] in
            switch part {
            case .sources(_, let data): data.sources
            case .inlineCitation(_, let data): data.sources
            default: []
            }
        }
        let tail = parts.last?.aiuxKey
        return VStack(alignment: isUser ? .trailing : .leading, spacing: AIESpace.s2) {
            if let attachments = message.attachments, !attachments.isEmpty {
                AIEAttachmentGroup {
                    ForEach(attachments) { attachment in
                        AIEAttachment(data: attachment, size: .sm, onTap: {
                            onEvent(AIEEvent(AIUXAction.attachmentOpen, [
                                "attachmentId": .string(attachment.id),
                            ]))
                        })
                    }
                }
                // A row that does not overflow sits on the message's side.
                .defaultScrollAnchor(isUser ? .trailing : .leading, for: .alignment)
            }
            ForEach(parts.filter { AIUXConversationPresentation.isVisible($0, in: model) }, id: \.aiuxKey) { part in
                if case .text(let id, let text) = part {
                    textBubble(
                        text,
                        streaming: message.streaming == true && part.aiuxKey == tail,
                        literal: message.isLiteral(textPartID: id),
                        sources: sources,
                        onEvent: events.handler(for: part, in: messageID)
                    )
                } else {
                    AIUXElementPartView(part: part, model: model, messageID: messageID)
                }
            }
            if thinking {
                AIUXThinkingLine()
            }
            if let errorText = message.errorText {
                AIEMessageError(errorText: errorText) {
                    onEvent(AIEMessagePresentation.errorRetryEvent(messageID: message.id))
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: isUser ? .trailing : .leading)
    }

    private func textBubble(
        _ text: String,
        streaming: Bool,
        literal: Bool,
        sources: [AIESourceData],
        onEvent: @escaping AIEEventHandler
    ) -> some View {
        let response = AIEMessageResponse(
            text, streaming: streaming, literal: literal, sources: sources, onEvent: onEvent)
        return AIEBubble(variant: isUser ? .muted : .ghost, align: isUser ? .end : .start) {
            if isUser {
                // Hugs short text; the markdown alone always takes the full width.
                ViewThatFits(in: .horizontal) {
                    response.fixedSize(horizontal: true, vertical: false)
                    response
                }
            } else {
                response
            }
        }
    }
}

/// Shown while a reply has started and has nothing to show yet.
struct AIUXThinkingLine: View {
    var body: some View {
        AIETraceLine(status: .running, title: "Thinking")
    }
}

/// One non-text part drawn by its element, or by the protocol view behind a
/// native placeholder.
struct AIUXElementPartView: View {
    let part: AIEChatPartData
    let model: AIUXChatModel
    var messageID: String?

    private let events = AIUXElementEvents()

    var body: some View {
        content.frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private var content: some View {
        let onEvent = events.handler(for: part, in: messageID)
        switch part {
        case .text(_, let text):
            AIEMessageResponse(text, onEvent: onEvent)
        case .reasoning(_, let data):
            AIEReasoningView(data: data, onEvent: onEvent)
        case .tool(let data):
            AIEToolView(data: data, onEvent: onEvent)
        case .chainOfThought(_, let data):
            AIEChainOfThoughtView(data: data)
        case .checkpoint(let data):
            AIECheckpointView(data: data, onEvent: onEvent)
        case .confirmation(let data):
            AIEConfirmationView(data: data, onEvent: onEvent)
        case .context(_, let data):
            AIEContextView(data: data)
        case .fileTree(_, let data):
            AIEFileTreeView(data: data, onEvent: onEvent)
        case .inlineCitation(_, let data):
            AIEInlineCitationView(data: data, onEvent: onEvent)
        case .plan(_, let data):
            AIEPlanView(data: data, onEvent: onEvent)
        case .queue(_, let data):
            AIEQueueView(data: data, onEvent: onEvent)
        case .sources(_, let data):
            AIESourcesView(data: data, onEvent: onEvent)
        case .stackTrace(_, let data):
            AIEStackTraceView(data: data, onEvent: onEvent)
        case .subagent(_, let data):
            AIESubagentView(data: data, onEvent: onEvent)
        case .suggestion(_, let data):
            AIESuggestionView(data: data, onEvent: onEvent)
        case .task(_, let data):
            AIETaskView(data: data, onEvent: onEvent)
        case .terminal(_, let data):
            AIETerminalView(data: data, onEvent: onEvent)
        case .testResults(_, let data):
            AIETestResultsView(data: data, onEvent: onEvent)
        case .unsupported:
            if let native = model.nativePart(for: part) {
                AIPartView(part: native, messageID: messageID)
            }
        }
    }
}

/// One row of the message list, held to the reading column.
struct AIUXConversationRowView: View {
    let row: AIUXConversationRow
    let model: AIUXChatModel

    var body: some View {
        content
            .frame(maxWidth: AIESize.column, alignment: .leading)
            .frame(maxWidth: .infinity)
    }

    @ViewBuilder private var content: some View {
        switch row.content {
        case .message(let message, let thinking):
            AIUXMessageContent(
                message: message, thinking: thinking, model: model, messageID: message.id)
                .accessibilityElement(children: .contain)
                .accessibilityLabel(label(for: message))
        case .thinking:
            AIUXThinkingLine()
                .frame(maxWidth: .infinity, alignment: .leading)
        case .activity(let parts):
            VStack(alignment: .leading, spacing: AIESpace.s2) {
                ForEach(parts, id: \.aiuxKey) { part in
                    AIUXElementPartView(part: part, model: model)
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Session activity")
        }
    }

    private func label(for message: AIEChatMessageData) -> String {
        switch message.role {
        case .user: "You"
        case .system: "System message"
        case .assistant: message.header == "Tool" ? "Tool output" : "Assistant"
        }
    }
}
