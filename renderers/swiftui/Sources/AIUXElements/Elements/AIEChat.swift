import SwiftUI

/// SPEC size: gap between the blocks of one message.
private let aieChatContentGap: CGFloat = 10

// MARK: - Presentation

public struct AIEChatEmptyState: Equatable, Sendable {
    public var title: String
    public var description: String
}

/// A row of the conversation.
public struct AIEChatRow: Equatable, Identifiable, Sendable {
    public var id: String
    /// Nil for the free standing "Thinking" row.
    public var message: AIEChatMessageData?
    public var showsThinking: Bool

    /// The reader's messages anchor the scroll.
    public var isAnchor: Bool { message?.role == .user }
}

/// What a chat shows: its rows, the latest suggestions and the composer.
public struct AIEChatPresentation: Equatable, Sendable {
    /// Set when there is nothing to show yet.
    public var empty: AIEChatEmptyState?
    public var rows: [AIEChatRow]
    /// The latest message's suggestions, shown above the input.
    public var suggestions: [AIESuggestionItemData]
    /// The composer's data. Its status falls back to the chat's.
    public var input: AIEPromptInputData

    private static let thinkingRowID = "aiux.chat.thinking"

    public init(data: AIEChatData) {
        let busy = data.status == .submitted || data.status == .streaming
        let last = data.messages.last
        let parts = last.map { AIEChatMessagePresentation.parts(of: $0) } ?? []

        // A reply that has started and has nothing to show waits inside its message;
        // one that has not started waits on a row of its own.
        var waitsInLast = false
        var waitsBelow = false
        if let last, last.role != .user {
            waitsInLast = (busy || last.streaming == true)
                && (last.errorText ?? "").isEmpty
                && !parts.contains { $0.aieChatIsVisible }
        } else if busy {
            waitsBelow = true
        } else if last == nil {
            empty = AIEChatEmptyState(
                title: data.emptyTitle ?? "Start a conversation",
                description: data.emptyDescription ?? "Send a message to begin."
            )
        }

        var seen: [String: Int] = [:]
        var rows: [AIEChatRow] = []
        for (index, message) in data.messages.enumerated() {
            let count = seen[message.id, default: 0] + 1
            seen[message.id] = count
            let waiting = waitsInLast && index == data.messages.count - 1
            guard waiting || Self.hasRow(message) else { continue }
            // Repeated ids would confuse the list, so later ones get a suffix.
            let id = count == 1 ? message.id : "\(message.id)#\(count)"
            rows.append(AIEChatRow(id: id, message: message, showsThinking: waiting))
        }
        if waitsBelow {
            rows.append(AIEChatRow(id: Self.thinkingRowID, message: nil, showsThinking: true))
        }
        self.rows = rows

        suggestions = parts.flatMap { part -> [AIESuggestionItemData] in
            if case .suggestion(_, let data) = part { data.suggestions } else { [] }
        }
        var input = data.input ?? AIEPromptInputData()
        input.status = input.status ?? data.status
        self.input = input
    }

    /// A message with nothing to draw gets no row, so it leaves no gap.
    private static func hasRow(_ message: AIEChatMessageData) -> Bool {
        AIEChatMessagePresentation.parts(of: message).contains { $0.aieChatIsVisible }
            || !(message.attachments ?? []).isEmpty
            || !(message.actions ?? []).isEmpty
            || !(message.errorText ?? "").isEmpty
            || !(message.header ?? "").isEmpty
            || !(message.footer ?? "").isEmpty
    }
}

/// A part with an identity that follows it, so open state survives new parts arriving.
public struct AIEChatKeyedPart: Equatable, Identifiable, Sendable {
    public var id: String
    public var part: AIEChatPartData
}

/// One trace column of neighbouring trace parts, or a single other part.
public struct AIEChatPartGroup: Equatable, Identifiable, Sendable {
    public var isTrace: Bool
    /// Never empty.
    public var parts: [AIEChatKeyedPart]

    public var id: String { parts.first?.id ?? "" }
}

/// The parts of one message and the events its footer sends.
public struct AIEChatMessagePresentation: Equatable, Sendable {
    /// The message as the message element reads it. Its text is every text part,
    /// and is what Copy writes.
    public var data: AIEMessageData
    /// Visible parts in order, with consecutive trace-like parts gathered together.
    public var groups: [AIEChatPartGroup]
    /// Targets of the `aiux-cite:<id>` links in the message's text.
    public var sources: [AIESourceData]
    /// The text part that is still arriving, which shows the caret.
    public var streamingPartID: String?

    public init(message: AIEChatMessageData) {
        let parts = Self.parts(of: message)
        let text = parts.compactMap { part -> String? in
            if case .text(_, let text) = part { text } else { nil }
        }
        data = AIEMessageData(
            id: message.id,
            role: message.role,
            text: text.joined(separator: "\n\n"),
            streaming: message.streaming,
            attachments: message.attachments,
            header: message.header,
            footer: message.footer,
            avatarUrl: message.avatarUrl,
            avatarName: message.avatarName,
            actions: message.actions,
            feedback: message.feedback,
            errorText: message.errorText
        )

        var seen: [String: Int] = [:]
        var groups: [AIEChatPartGroup] = []
        for part in parts where part.aieChatIsVisible {
            let key = part.aieChatKey
            let count = seen[key, default: 0] + 1
            seen[key] = count
            let keyed = AIEChatKeyedPart(id: count == 1 ? key : "\(key)#\(count)", part: part)
            let isTrace = part.aieChatIsTrace
            if isTrace, groups.last?.isTrace == true {
                groups[groups.count - 1].parts.append(keyed)
            } else {
                groups.append(AIEChatPartGroup(isTrace: isTrace, parts: [keyed]))
            }
        }
        self.groups = groups

        sources = parts.flatMap { part -> [AIESourceData] in
            switch part {
            case .sources(_, let data): data.sources
            case .inlineCitation(_, let data): data.sources
            default: []
            }
        }

        // Suggestions and unknown parts after the text must not stop it streaming.
        if message.streaming == true, let tail = groups.last?.parts.last,
           case .text = tail.part {
            streamingPartID = tail.id
        }
    }

    /// The parts of a message. Plain `text` reads as one text part after any other parts.
    public static func parts(of message: AIEChatMessageData) -> [AIEChatPartData] {
        let parts = message.parts ?? []
        guard let text = message.text, !text.isEmpty,
              !parts.contains(where: { if case .text = $0 { true } else { false } })
        else { return parts }
        return parts + [.text(id: "\(message.id)-text", text: text)]
    }

    /// A footer or menu action's event. It carries this message's id.
    public func event(for action: AIEMessageAction) -> AIEEvent {
        AIEMessagePresentation.event(for: action, messageID: data.id)
    }

    /// `aiux.error.retry` for this message.
    public var retryEvent: AIEEvent {
        AIEMessagePresentation.errorRetryEvent(messageID: data.id)
    }
}

extension AIEChatPartData {
    /// False for parts that draw nothing in the message list: unknown types, empty
    /// content, and suggestions, which sit above the input instead.
    var aieChatIsVisible: Bool {
        switch self {
        case .text(_, let text): !text.isEmpty
        case .reasoning(_, let data): AIEReasoningPresentation(data: data).isVisible
        case .sources(_, let data): !data.sources.isEmpty
        case .inlineCitation(_, let data): !(data.text ?? "").isEmpty || !data.sources.isEmpty
        case .queue(_, let data): !data.items.isEmpty
        case .fileTree(_, let data): !data.entries.isEmpty
        case .chainOfThought, .checkpoint, .confirmation, .context, .plan, .stackTrace,
             .subagent, .task, .terminal, .testResults, .tool: true
        case .suggestion, .unsupported: false
        }
    }

    /// Parts that draw as trace lines. Neighbours share one trace column.
    var aieChatIsTrace: Bool {
        switch self {
        case .chainOfThought, .confirmation, .plan, .queue, .reasoning, .sources, .stackTrace,
             .subagent, .task, .terminal, .testResults, .tool: true
        case .checkpoint, .context, .fileTree, .inlineCitation, .suggestion, .text,
             .unsupported: false
        }
    }

    /// The part's id, as events raised by it report it. Nil for unknown types.
    public var aieChatPartID: String? {
        switch self {
        case .tool(let data): data.id
        case .checkpoint(let data): data.id
        case .confirmation(let data): data.id
        case .text(let id, _), .reasoning(let id, _), .chainOfThought(let id, _),
             .context(let id, _), .fileTree(let id, _), .inlineCitation(let id, _),
             .plan(let id, _), .queue(let id, _), .sources(let id, _), .stackTrace(let id, _),
             .subagent(let id, _), .suggestion(let id, _), .task(let id, _),
             .terminal(let id, _), .testResults(let id, _): id
        case .unsupported: nil
        }
    }

    var aieChatKey: String {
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
        case .unsupported(let type): "unsupported:\(type)"
        }
    }
}

// MARK: - Event targets

extension AIEEvent {
    /// The event with the message and part that raised it, so hosts can identify the target.
    public func aieFrom(messageID: String, partID: String) -> AIEEvent {
        var event = self
        event.payload["messageId"] = .string(messageID)
        event.payload["partId"] = .string(partID)
        return event
    }
}

extension AIEChatMessageData {
    /// A suggestion's event, drawn above the input, tagged with the part of this
    /// message that offered it.
    public func aieTaggingSuggestion(_ event: AIEEvent) -> AIEEvent {
        let part = (parts ?? []).first { part in
            guard case .suggestion(_, let data) = part else { return false }
            return data.suggestions.contains { .string($0.id) == event.payload["suggestionId"] }
        }
        guard let partID = part?.aieChatPartID else { return event }
        return event.aieFrom(messageID: id, partID: partID)
    }
}

// MARK: - Slots

/// The chat frame: the conversation above, the footer pinned below it in a
/// 720 pt column. Dragging the conversation down dismisses the keyboard.
///
///     AIEChat {
///         AIEMessageScroller(items: rows, isAnchor: \.isAnchor) { row in ... }
///     } footer: {
///         AIEPromptInputView(data: input, onEvent: send)
///     }
public struct AIEChat<Conversation: View, Footer: View>: View {
    private let conversation: Conversation
    private let footer: Footer

    @AIEColors private var colors

    public init(
        @ViewBuilder conversation: () -> Conversation,
        @ViewBuilder footer: () -> Footer
    ) {
        self.conversation = conversation()
        self.footer = footer()
    }

    public var body: some View {
        conversation
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(alignment: .leading, spacing: AIESpace.s2) { footer }
                    .frame(maxWidth: AIESize.column, alignment: .leading)
                    .padding(.horizontal, AIESpace.s4)
                    .padding(.vertical, AIESpace.s2)
                    .frame(maxWidth: .infinity)
                    // Under the keyboard too, so rows never show around its corners.
                    .background { colors.background.ignoresSafeArea() }
            }
            .foregroundStyle(colors.foreground)
            .background(colors.background)
    }
}

/// Shown while a reply has started and has nothing to show yet.
public struct AIEChatThinking: View {
    public init() {}

    public var body: some View {
        AIETraceLine(status: .running, title: "Thinking")
    }
}

/// One title and one sentence, centred. Scrolls when the keyboard leaves little room.
public struct AIEChatEmpty: View {
    private let title: String
    private let description: String

    @AIEColors private var colors

    public init(title: String, description: String) {
        self.title = title
        self.description = description
    }

    public var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: AIESpace.s2) {
                    Text(title)
                        .aieText(.xl, weight: .semibold)
                        .foregroundStyle(colors.foreground)
                        .accessibilityAddTraits(.isHeader)
                    Text(description)
                        .aieText(.sm)
                        .foregroundStyle(colors.mutedForeground)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: AIESize.column)
                .padding(AIESpace.s4)
                .frame(maxWidth: .infinity, minHeight: geometry.size.height)
            }
        }
    }
}

/// One part drawn by its element. Suggestions and unknown types render nothing.
/// `role` places a text part: the reader's muted bubble or the assistant's plain
/// text. `sources` are the targets of `aiux-cite:` links in a text part.
public struct AIEChatPart: View {
    private let part: AIEChatPartData
    private let role: AIEMessageRole
    private let streaming: Bool
    private let literal: Bool?
    private let sources: [AIESourceData]
    private let onEvent: AIEEventHandler

    public init(
        part: AIEChatPartData,
        role: AIEMessageRole = .assistant,
        streaming: Bool = false,
        literal: Bool? = nil,
        sources: [AIESourceData] = [],
        onEvent: @escaping AIEEventHandler = { _ in }
    ) {
        self.part = part
        self.role = role
        self.streaming = streaming
        self.literal = literal
        self.sources = sources
        self.onEvent = onEvent
    }

    public var body: some View {
        switch part {
        case .text(_, let text):
            AIEChatTextBubble(
                text: text, role: role, streaming: streaming,
                literal: literal ?? (role != .assistant), sources: sources, onEvent: onEvent)
        case .reasoning(_, let data): AIEReasoningView(data: data, onEvent: onEvent)
        case .tool(let data): AIEToolView(data: data, onEvent: onEvent)
        case .chainOfThought(_, let data): AIEChainOfThoughtView(data: data)
        case .checkpoint(let data): AIECheckpointView(data: data, onEvent: onEvent)
        case .confirmation(let data): AIEConfirmationView(data: data, onEvent: onEvent)
        case .context(_, let data): AIEContextView(data: data)
        case .fileTree(_, let data): AIEFileTreeView(data: data, onEvent: onEvent)
        case .inlineCitation(_, let data): AIEInlineCitationView(data: data, onEvent: onEvent)
        case .plan(_, let data): AIEPlanView(data: data, onEvent: onEvent)
        case .queue(_, let data): AIEQueueView(data: data, onEvent: onEvent)
        case .sources(_, let data): AIESourcesView(data: data, onEvent: onEvent)
        case .stackTrace(_, let data): AIEStackTraceView(data: data, onEvent: onEvent)
        case .subagent(_, let data): AIESubagentView(data: data, onEvent: onEvent)
        case .task(_, let data): AIETaskView(data: data, onEvent: onEvent)
        case .terminal(_, let data): AIETerminalView(data: data, onEvent: onEvent)
        case .testResults(_, let data): AIETestResultsView(data: data, onEvent: onEvent)
        case .suggestion, .unsupported: EmptyView()
        }
    }
}

private struct AIEChatTextBubble: View {
    let text: String
    let role: AIEMessageRole
    let streaming: Bool
    let literal: Bool
    let sources: [AIESourceData]
    let onEvent: AIEEventHandler

    var body: some View {
        // Alignment and bubble style are the message element's.
        let style = AIEMessagePresentation(data: AIEMessageData(id: "", role: role, text: text))
        AIEBubble(variant: style.variant, align: style.align) {
            if style.align == .end {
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

    private var response: some View {
        AIEMessageResponse(
            text, streaming: streaming, literal: literal, sources: sources, onEvent: onEvent)
    }
}

/// One message and its parts: text, element parts and shared trace columns, in
/// order. Footer and error events carry the message's id. A long press on its
/// text offers the footer's actions. `thinking` shows the "Thinking" line.
public struct AIEChatMessage: View {
    private let message: AIEChatMessageData
    private let thinking: Bool
    private let onEvent: AIEEventHandler

    public init(
        message: AIEChatMessageData,
        thinking: Bool = false,
        onEvent: @escaping AIEEventHandler = { _ in }
    ) {
        self.message = message
        self.thinking = thinking
        self.onEvent = onEvent
    }

    public var body: some View {
        // The copied check never carries over to another message.
        AIEChatMessageStateView(message: message, thinking: thinking, onEvent: onEvent)
            .id(message.id)
    }
}

private struct AIEChatMessageStateView: View {
    let message: AIEChatMessageData
    let thinking: Bool
    let onEvent: AIEEventHandler

    @State private var copy = AIEMessageCopyState()

    var body: some View {
        let presentation = AIEChatMessagePresentation(message: message)
        let data = presentation.data
        let style = AIEMessagePresentation(data: data)
        AIEMessageRow(
            align: style.align,
            header: data.header.flatMap { $0.isEmpty ? nil : $0 },
            avatar: {
                if data.avatarUrl != nil || data.avatarName != nil {
                    AIEMessageAvatar(url: data.avatarUrl, name: data.avatarName)
                }
            },
            footer: { footer(presentation, style) },
            content: { content(presentation, style) }
        )
        .accessibilityElement(children: .contain)
        .task(id: copy.presses) {
            guard copy.isCopied else { return }
            try? await Task.sleep(for: .seconds(2))
            if !Task.isCancelled { copy.expire() }
        }
    }

    private func content(
        _ presentation: AIEChatMessagePresentation,
        _ style: AIEMessagePresentation
    ) -> some View {
        let data = presentation.data
        let isEnd = style.align == .end
        let edge: Alignment = isEnd ? .trailing : .leading
        return VStack(alignment: isEnd ? .trailing : .leading, spacing: aieChatContentGap) {
            if let attachments = data.attachments, !attachments.isEmpty {
                AIEAttachmentGroup {
                    ForEach(attachments) { attachment in
                        AIEAttachment(data: attachment, size: .sm, onTap: {
                            onEvent(AIEEvent(
                                "aiux.attachment.open", ["attachmentId": .string(attachment.id)]))
                        })
                    }
                }
                // A row that does not overflow sits on the message's side.
                .defaultScrollAnchor(isEnd ? .trailing : .leading, for: .alignment)
            }
            ForEach(presentation.groups) { group in
                if group.isTrace {
                    AIETrace {
                        ForEach(group.parts) { item in
                            AIEChatPart(part: item.part, onEvent: handler(for: item.part))
                        }
                    }
                } else {
                    ForEach(group.parts) { item in
                        let part = AIEChatPart(
                            part: item.part,
                            role: data.role,
                            streaming: item.id == presentation.streamingPartID,
                            literal: item.part.aieChatPartID.map(message.isLiteral(textPartID:)),
                            sources: presentation.sources,
                            onEvent: handler(for: item.part)
                        )
                        .frame(maxWidth: .infinity, alignment: edge)
                        if case .text = item.part {
                            part.contextMenu {
                                ForEach(style.actions, id: \.self) { menuItem($0, presentation) }
                            }
                        } else {
                            part
                        }
                    }
                }
            }
            if thinking { AIEChatThinking() }
            if let errorText = data.errorText, !errorText.isEmpty {
                AIEMessageError(errorText: errorText) { onEvent(presentation.retryEvent) }
            }
        }
        .frame(maxWidth: .infinity, alignment: edge)
    }

    /// Events from a part also carry this message's id and the part's.
    private func handler(for part: AIEChatPartData) -> AIEEventHandler {
        guard let partID = part.aieChatPartID else { return onEvent }
        let onEvent = onEvent
        let messageID = message.id
        return { onEvent($0.aieFrom(messageID: messageID, partID: partID)) }
    }

    @ViewBuilder private func footer(
        _ presentation: AIEChatMessagePresentation,
        _ style: AIEMessagePresentation
    ) -> some View {
        let note = presentation.data.footer ?? ""
        if !note.isEmpty || !style.actions.isEmpty {
            let isEnd = style.align == .end
            ViewThatFits(in: .horizontal) {
                HStack(spacing: AIESpace.s2) { footerParts(note, presentation, style) }
                VStack(alignment: isEnd ? .trailing : .leading, spacing: AIESpace.s2) {
                    footerParts(note, presentation, style)
                }
            }
            // Cancels the row's inset: the buttons' own padding already lines their
            // icons up with the text above, in a bubble or not.
            .padding(.horizontal, -AIESpace.s3)
        }
    }

    @ViewBuilder private func footerParts(
        _ note: String,
        _ presentation: AIEChatMessagePresentation,
        _ style: AIEMessagePresentation
    ) -> some View {
        if !note.isEmpty { Text(note) }
        if !style.actions.isEmpty {
            AIEMessageActions(
                actions: style.actions,
                feedback: presentation.data.feedback,
                isCopied: copy.isCopied,
                onAction: { perform($0, presentation) }
            )
        }
    }

    @ViewBuilder private func menuItem(
        _ action: AIEMessageAction,
        _ presentation: AIEChatMessagePresentation
    ) -> some View {
        let title = AIEMessagePresentation.label(for: action)
        let icon = Image(aieMenuIcon: AIEMessagePresentation.icon(for: action))
        if action == .good || action == .bad {
            // A toggle gives the system checkmark; choosing it again reports it again.
            Toggle(isOn: Binding(
                get: {
                    AIEMessagePresentation.isSelected(action, feedback: presentation.data.feedback)
                },
                set: { _ in perform(action, presentation) }
            )) {
                Text(title)
                icon
            }
        } else {
            Button { perform(action, presentation) } label: {
                Text(title)
                icon
            }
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

// MARK: - Data view

/// A whole chat drawn from data: the conversation, the latest suggestions and
/// the composer. Give it a bounded height. `onAttach` runs after
/// `aiux.composer.attach`.
///
/// The scroll position and the draft belong to one conversation. To show a
/// different one, give the view a new `.id(_:)`.
///
///     AIEChatView(data: chat, onEvent: handle).id(conversation.id)
public struct AIEChatView: View {
    private let data: AIEChatData
    private let onEvent: AIEEventHandler
    private let onAttach: (() -> Void)?

    public init(
        data: AIEChatData,
        onEvent: @escaping AIEEventHandler = { _ in },
        onAttach: (() -> Void)? = nil
    ) {
        self.data = data
        self.onEvent = onEvent
        self.onAttach = onAttach
    }

    public var body: some View {
        let presentation = AIEChatPresentation(data: data)
        AIEChat {
            if let empty = presentation.empty {
                AIEChatEmpty(title: empty.title, description: empty.description)
            } else {
                AIEMessageScroller(
                    items: presentation.rows,
                    configuration: AIEScrollerConfiguration(
                        autoScroll: true, defaultPosition: .lastAnchor),
                    isAnchor: { $0.isAnchor }
                ) { row in
                    Group {
                        if let message = row.message {
                            AIEChatMessage(
                                message: message, thinking: row.showsThinking, onEvent: onEvent)
                        } else {
                            AIEChatThinking()
                        }
                    }
                    .frame(maxWidth: AIESize.column, alignment: .leading)
                    .frame(maxWidth: .infinity)
                }
            }
        } footer: {
            AIESuggestionView(
                data: AIESuggestionData(suggestions: presentation.suggestions),
                onEvent: { onEvent(data.messages.last?.aieTaggingSuggestion($0) ?? $0) })
            AIEPromptInputView(data: presentation.input, onEvent: onEvent, onAttach: onAttach)
        }
    }
}
