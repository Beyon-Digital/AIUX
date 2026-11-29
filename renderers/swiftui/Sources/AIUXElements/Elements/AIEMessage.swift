import SwiftUI

/// SPEC size: the block caret under text that is still arriving.
private let aieMessageCaretWidth: CGFloat = 8

// MARK: - Presentation

/// Alignment, bubble style and footer actions. Unknown roles read as assistant.
public struct AIEMessagePresentation: Equatable, Sendable {
    public var align: AIEAlign
    public var variant: AIEBubbleVariant
    /// Footer actions, in order, without repeats.
    public var actions: [AIEMessageAction]
    /// False when there is no text and none is on its way.
    public var showsBubble: Bool

    public init(data: AIEMessageData) {
        let isUser = data.role == .user
        align = isUser ? .end : .start
        variant = isUser ? .muted : .ghost
        var seen: [AIEMessageAction] = []
        for action in data.actions ?? [] where !seen.contains(action) { seen.append(action) }
        actions = seen
        showsBubble = !data.text.isEmpty || data.streaming == true
    }

    /// Accessibility label and menu title of an action.
    public static func label(for action: AIEMessageAction) -> String {
        switch action {
        case .copy: "Copy"
        case .retry: "Retry response"
        case .good: "Good response"
        case .bad: "Bad response"
        case .edit: "Edit"
        }
    }

    public static func icon(for action: AIEMessageAction) -> AIEIconName {
        switch action {
        case .copy: .copy
        case .retry: .rotateCcw
        case .good: .thumbsUp
        case .bad: .thumbsDown
        case .edit: .pencil
        }
    }

    /// True for the feedback button that matches the message's feedback.
    public static func isSelected(_ action: AIEMessageAction, feedback: AIEFeedback?) -> Bool {
        switch action {
        case .good: feedback == .good
        case .bad: feedback == .bad
        case .copy, .retry, .edit: false
        }
    }

    /// The event a footer or context menu action emits.
    public static func event(for action: AIEMessageAction, messageID: String) -> AIEEvent {
        var payload: [String: AIEJSONValue] = ["messageId": .string(messageID)]
        let name: String
        switch action {
        case .copy: name = "aiux.message.copy"
        case .retry: name = "aiux.message.retry"
        case .edit: name = "aiux.message.edit"
        case .good, .bad:
            name = "aiux.message.feedback"
            payload["value"] = .string(action.rawValue)
        }
        return AIEEvent(name, payload)
    }

    /// `aiux.error.retry` for a failed message.
    public static func errorRetryEvent(messageID: String) -> AIEEvent {
        AIEEvent("aiux.error.retry", ["messageId": .string(messageID)])
    }

    /// `aiux.link.open`, or nil for a citation link, which is not a page to open.
    public static func linkEvent(_ url: URL) -> AIEEvent? {
        guard url.scheme?.lowercased() != "aiux-cite" else { return nil }
        return AIEEvent("aiux.link.open", ["url": .string(url.absoluteString)])
    }
}

// MARK: - Copy state

/// The check shown after copying. Each press restarts its two seconds.
public struct AIEMessageCopyState: Equatable, Sendable {
    public private(set) var presses = 0
    public private(set) var isCopied = false

    public init() {}

    public mutating func copy() {
        presses += 1
        isCopied = true
    }

    public mutating func expire() {
        isCopied = false
    }
}

// MARK: - Slots

/// A 32 pt picture, or the first letter of the name.
public struct AIEMessageAvatar: View {
    private let url: String?
    private let name: String?

    @AIEColors private var colors

    public init(url: String? = nil, name: String? = nil) {
        self.url = url
        self.name = name
    }

    static func initial(of name: String?) -> String {
        name?.trimmingCharacters(in: .whitespacesAndNewlines).first.map { String($0).uppercased() } ?? ""
    }

    public var body: some View {
        Group {
            if let url, let address = URL(string: url) {
                AsyncImage(url: address) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    letter
                }
            } else {
                letter
            }
        }
        .frame(width: AIESpace.s8, height: AIESpace.s8)
        .clipShape(Circle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name ?? "")
        .accessibilityHidden((name ?? "").isEmpty)
    }

    private var letter: some View {
        Text(Self.initial(of: name))
            .aieText(.xs, weight: .medium)
            .foregroundStyle(colors.mutedForeground)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(colors.muted)
    }
}

/// Markdown with a caret while streaming. `aiux-cite:<id>` links become inline
/// citations for the matching source. Emits `aiux.link.open` and
/// `aiux.citation.open`; nothing is opened here. `literal` text is shown as
/// written, which is how text from tool, system and user roles is drawn.
public struct AIEMessageResponse: View {
    private let text: String
    private let streaming: Bool
    private let literal: Bool
    private let sources: [AIESourceData]
    private let onEvent: AIEEventHandler

    @AIEColors private var colors
    @ScaledMetric(relativeTo: .subheadline) private var caretHeight = AIESize.icon

    public init(
        _ text: String,
        streaming: Bool = false,
        literal: Bool = false,
        sources: [AIESourceData] = [],
        onEvent: @escaping AIEEventHandler = { _ in }
    ) {
        self.text = text
        self.streaming = streaming
        self.literal = literal
        self.sources = sources
        self.onEvent = onEvent
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: AIESpace.s1) {
            if text.isEmpty {
                EmptyView()
            } else if literal {
                Text(verbatim: text)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                AIEMarkdown(
                    text,
                    streaming: streaming,
                    onLink: { url in
                        if let event = AIEMessagePresentation.linkEvent(url) { onEvent(event) }
                    },
                    citation: citation
                )
                // A source can arrive after the text that cites it.
                .environment(\.aieMarkdownCitationIDs, Set(sources.map(\.id)))
            }
            if streaming {
                Rectangle()
                    .fill(colors.mutedForeground)
                    .frame(width: aieMessageCaretWidth, height: caretHeight)
                    .accessibilityElement()
                    .accessibilityLabel("Responding")
            }
        }
    }

    private var citation: ((String) -> AnyView)? {
        guard !sources.isEmpty else { return nil }
        return { id in
            AnyView(AIEInlineCitation(sources: Array(sources.filter { $0.id == id }.prefix(1))) { source in
                onEvent(AIEInlineCitationPresentation.openEvent(source))
            })
        }
    }
}

/// A destructive line with a Retry button.
public struct AIEMessageError: View {
    private let errorText: String
    private let onRetry: (() -> Void)?

    @AIEColors private var colors

    public init(errorText: String, onRetry: (() -> Void)? = nil) {
        self.errorText = errorText
        self.onRetry = onRetry
    }

    public var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: AIESpace.s2) {
                message.lineLimit(1)
                retry
            }
            VStack(alignment: .leading, spacing: AIESpace.s2) {
                message
                retry
            }
        }
    }

    private var message: some View {
        HStack(alignment: .firstTextBaseline, spacing: AIESpace.s2) {
            AIEIcon(.circleAlert)
                .alignmentGuide(.firstTextBaseline) { $0[.bottom] - $0.height * 0.2 }
            Text(errorText)
                .aieText(.sm)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(colors.destructive)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Error: \(errorText)")
    }

    @ViewBuilder private var retry: some View {
        if let onRetry {
            Button("Retry", action: onRetry)
                .buttonStyle(.aie(.outline, size: .sm))
        }
    }
}

/// The footer's icon buttons. Feedback buttons fill and read as selected.
public struct AIEMessageActions: View {
    private let actions: [AIEMessageAction]
    private let feedback: AIEFeedback?
    private let isCopied: Bool
    private let onAction: (AIEMessageAction) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        actions: [AIEMessageAction],
        feedback: AIEFeedback? = nil,
        isCopied: Bool = false,
        onAction: @escaping (AIEMessageAction) -> Void
    ) {
        self.actions = actions
        self.feedback = feedback
        self.isCopied = isCopied
        self.onAction = onAction
    }

    public var body: some View {
        HStack(spacing: AIESpace.s1) {
            ForEach(actions, id: \.self) { action in
                button(action)
            }
        }
    }

    private func button(_ action: AIEMessageAction) -> some View {
        let selected = AIEMessagePresentation.isSelected(action, feedback: feedback)
        let copied = action == .copy && isCopied
        let icon = copied ? .check : AIEMessagePresentation.icon(for: action)
        return Button { onAction(action) } label: {
            AIEMessageActionIcon(name: icon, filled: selected)
                .animation(reduceMotion ? nil : .easeOut(duration: AIEMotion.fast), value: copied)
        }
        .buttonStyle(.aie(selected ? .secondary : .ghost, size: .iconSm))
        .accessibilityLabel(copied ? "Copied" : AIEMessagePresentation.label(for: action))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Fills the outline when selected, so state does not rest on colour.
private struct AIEMessageActionIcon: View {
    let name: AIEIconName
    let filled: Bool

    @ScaledMetric(relativeTo: .body) private var size = AIESize.icon

    var body: some View {
        AIEIcon(name)
            .background {
                if filled {
                    name.path
                        .applying(CGAffineTransform(scaleX: size / 24, y: size / 24))
                        .fill()
                        .accessibilityHidden(true)
                }
            }
    }
}

// MARK: - Data view

/// A chat message drawn from data. A long press offers the footer's actions.
/// `sources` are the targets of `aiux-cite:<id>` links in the text.
public struct AIEMessageView: View {
    private let data: AIEMessageData
    private let sources: [AIESourceData]
    private let onEvent: AIEEventHandler

    public init(
        data: AIEMessageData,
        sources: [AIESourceData] = [],
        onEvent: @escaping AIEEventHandler = { _ in }
    ) {
        self.data = data
        self.sources = sources
        self.onEvent = onEvent
    }

    public var body: some View {
        // The copied check never carries over to another message.
        AIEMessageStateView(data: data, sources: sources, onEvent: onEvent)
            .id(data.id)
    }
}

private struct AIEMessageStateView: View {
    let data: AIEMessageData
    let sources: [AIESourceData]
    let onEvent: AIEEventHandler

    @State private var copy = AIEMessageCopyState()
    @AIEColors private var colors

    var body: some View {
        let presentation = AIEMessagePresentation(data: data)
        AIEMessageRow(
            align: presentation.align,
            header: data.header,
            avatar: {
                if data.avatarUrl != nil || data.avatarName != nil {
                    AIEMessageAvatar(url: data.avatarUrl, name: data.avatarName)
                }
            },
            footer: { footer(presentation) },
            content: { content(presentation) }
        )
        .task(id: copy.presses) {
            guard copy.isCopied else { return }
            try? await Task.sleep(for: .seconds(2))
            if !Task.isCancelled { copy.expire() }
        }
    }

    private func content(_ presentation: AIEMessagePresentation) -> some View {
        let isEnd = presentation.align == .end
        return VStack(alignment: isEnd ? .trailing : .leading, spacing: AIESpace.s2) {
            if let attachments = data.attachments, !attachments.isEmpty {
                AIEAttachmentGroup {
                    ForEach(attachments) { attachment in
                        AIEAttachment(data: attachment, size: .sm, onTap: {
                            onEvent(AIEEvent("aiux.attachment.open", ["attachmentId": .string(attachment.id)]))
                        })
                    }
                }
                // A row that does not overflow sits on the message's side.
                .defaultScrollAnchor(isEnd ? .trailing : .leading, for: .alignment)
            }
            if presentation.showsBubble {
                AIEBubble(variant: presentation.variant, align: presentation.align) {
                    if isEnd {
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
            if let errorText = data.errorText, !errorText.isEmpty {
                AIEMessageError(errorText: errorText) {
                    onEvent(AIEMessagePresentation.errorRetryEvent(messageID: data.id))
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: isEnd ? .trailing : .leading)
        .contextMenu {
            ForEach(presentation.actions, id: \.self) { menuItem($0) }
        }
    }

    private var response: some View {
        AIEMessageResponse(
            data.text, streaming: data.streaming ?? false, literal: data.role != .assistant,
            sources: sources, onEvent: onEvent)
    }

    @ViewBuilder private func footer(_ presentation: AIEMessagePresentation) -> some View {
        let text = data.footer ?? ""
        if !text.isEmpty || !presentation.actions.isEmpty {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: AIESpace.s2) { footerParts(text, presentation) }
                VStack(alignment: presentation.align == .end ? .trailing : .leading, spacing: AIESpace.s2) {
                    footerParts(text, presentation)
                }
            }
        }
    }

    @ViewBuilder private func footerParts(_ text: String, _ presentation: AIEMessagePresentation) -> some View {
        if !text.isEmpty { Text(text) }
        if !presentation.actions.isEmpty {
            AIEMessageActions(
                actions: presentation.actions,
                feedback: data.feedback,
                isCopied: copy.isCopied,
                onAction: perform
            )
        }
    }

    @ViewBuilder private func menuItem(_ action: AIEMessageAction) -> some View {
        let title = AIEMessagePresentation.label(for: action)
        let icon = Image(aieMenuIcon: AIEMessagePresentation.icon(for: action))
        if action == .good || action == .bad {
            // A toggle gives the system checkmark; choosing it again reports it again.
            Toggle(isOn: Binding(
                get: { AIEMessagePresentation.isSelected(action, feedback: data.feedback) },
                set: { _ in perform(action) }
            )) {
                Text(title)
                icon
            }
        } else {
            Button { perform(action) } label: {
                Text(title)
                icon
            }
        }
    }

    private func perform(_ action: AIEMessageAction) {
        if action == .copy {
            AIEClipboard.copy(data.text)
            copy.copy()
            AccessibilityNotification.Announcement("Copied").post()
        }
        onEvent(AIEMessagePresentation.event(for: action, messageID: data.id))
    }
}
