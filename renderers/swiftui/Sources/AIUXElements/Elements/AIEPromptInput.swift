import SwiftUI

// MARK: - Presentation

/// What the trailing button does.
public enum AIEPromptInputSubmit: Equatable, Sendable {
    case send, sending, stop
}

/// Placeholder and submit button of a composer.
public struct AIEPromptInputPresentation: Equatable, Sendable {
    public var placeholder: String
    /// `error` can send again.
    public var submit: AIEPromptInputSubmit

    public init(data: AIEPromptInputData) {
        placeholder = data.placeholder ?? "Send a message"
        switch data.status ?? .ready {
        case .ready, .error: submit = .send
        case .submitted: submit = .sending
        case .streaming: submit = .stop
        }
    }
}

// MARK: - Draft state

/// The draft: starts at `data.value` and is replaced when the host changes it.
public struct AIEPromptInputState: Equatable, Sendable {
    public private(set) var text: String
    /// Grows with each message sent; drives the send haptic.
    public private(set) var sentCount = 0

    public init(value: String? = nil) {
        text = value ?? ""
    }

    /// The host changed `data.value`. A removed value keeps the draft.
    public mutating func replace(with value: String?) {
        if let value { text = value }
    }

    /// The reader typed. Returns `aiux.composer.change`, or nil if nothing changed.
    public mutating func edit(_ newText: String) -> AIEEvent? {
        guard newText != text else { return nil }
        text = newText
        return AIEEvent("aiux.composer.change", ["text": .string(newText)])
    }

    public func canSend(_ data: AIEPromptInputData) -> Bool {
        guard data.disabled != true, AIEPromptInputPresentation(data: data).submit == .send else { return false }
        return !trimmed.isEmpty || !(data.attachments ?? []).isEmpty
    }

    /// Clears the draft and returns `aiux.composer.send`, or nil when it cannot be sent.
    public mutating func send(_ data: AIEPromptInputData) -> AIEEvent? {
        guard canSend(data) else { return nil }
        var payload: [String: AIEJSONValue] = [
            "text": .string(trimmed),
            "attachmentIds": .array((data.attachments ?? []).map { .string($0.id) }),
        ]
        if let selector = data.modelSelector {
            payload["modelId"] = .string(selector.selectedModelId)
            if let effort = selector.selectedEffortId { payload["effortId"] = .string(effort) }
        }
        text = ""
        sentCount += 1
        return AIEEvent("aiux.composer.send", payload)
    }

    private var trimmed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
}

// MARK: - Controls

/// Diameter of the round controls in a glass composer.
private let aieGlassControlDiameter: CGFloat = 28

/// What the composer's leading button is for. Either way it emits
/// `aiux.composer.attach`.
public enum AIEPromptInputAttachKind: String, Sendable {
    case files, options
}

private struct AIEPromptInputAttachKindKey: EnvironmentKey {
    static let defaultValue = AIEPromptInputAttachKind.files
}

public extension EnvironmentValues {
    var aiePromptInputAttachKind: AIEPromptInputAttachKind {
        get { self[AIEPromptInputAttachKindKey.self] }
        set { self[AIEPromptInputAttachKindKey.self] = newValue }
    }
}

public extension View {
    /// Draws the leading button of composers in this view as files or options.
    func aiePromptInputAttachKind(_ kind: AIEPromptInputAttachKind) -> some View {
        environment(\.aiePromptInputAttachKind, kind)
    }
}

// MARK: - Slots

/// The composer: attachments above a growing text area, then `actions` and the
/// send, spinner or stop button. The caller owns the draft and the send haptic.
///
///     AIEPromptInput(text: $text, canSend: !text.isEmpty, onSend: send) {
///         AIEPromptInputAttachments(attachments: files, onRemove: remove)
///     } actions: {
///         AIEPromptInputAttachButton { pickFile() }
///     }
public struct AIEPromptInput<Attachments: View, Actions: View>: View {
    @Binding private var text: String
    private let placeholder: String
    private let submit: AIEPromptInputSubmit
    private let canSend: Bool
    private let disabled: Bool
    private let onSend: () -> Void
    private let onStop: () -> Void
    private let attachments: Attachments
    private let actions: Actions

    @Environment(\.aieComposerStyle) private var composerStyle
    @Environment(\.aieComposerInChat) private var inChat

    /// `onSend` also fires for hardware Return; it is ignored unless `canSend`.
    public init(
        text: Binding<String>,
        placeholder: String = "Send a message",
        submit: AIEPromptInputSubmit = .send,
        canSend: Bool,
        disabled: Bool = false,
        onSend: @escaping () -> Void,
        onStop: @escaping () -> Void = {},
        @ViewBuilder attachments: () -> Attachments = { EmptyView() },
        @ViewBuilder actions: () -> Actions = { EmptyView() }
    ) {
        _text = text
        self.placeholder = placeholder
        self.submit = submit
        self.canSend = canSend
        self.disabled = disabled
        self.onSend = onSend
        self.onStop = onStop
        self.attachments = attachments()
        self.actions = actions()
    }

    public var body: some View {
        AIEInputGroup(
            text: $text,
            placeholder: placeholder,
            disabled: disabled,
            onSubmit: { if canSend { onSend() } },
            blockStart: { attachments },
            blockEnd: {
                HStack(spacing: AIESpace.s1) {
                    actions
                    Spacer(minLength: 0)
                    AIEPromptInputSubmitButton(
                        submit: submit, canSend: canSend, onSend: onSend, onStop: onStop)
                }
                .environment(
                    \.aieRoundIconDiameter,
                    composerStyle.usesGlass(inChat: inChat) ? aieGlassControlDiameter : nil)
            }
        )
    }
}

/// Attachment chips with remove buttons. Renders nothing without attachments.
public struct AIEPromptInputAttachments: View {
    private let attachments: [AIEAttachmentData]
    private let onRemove: (AIEAttachmentData) -> Void

    public init(attachments: [AIEAttachmentData], onRemove: @escaping (AIEAttachmentData) -> Void) {
        self.attachments = attachments
        self.onRemove = onRemove
    }

    public var body: some View {
        if !attachments.isEmpty {
            AIEAttachmentGroup {
                ForEach(attachments) { attachment in
                    AIEAttachment(data: attachment, size: .sm, onRemove: { onRemove(attachment) })
                }
            }
        }
    }
}

/// The leading button: a plus that asks for files, or an options button.
public struct AIEPromptInputAttachButton: View {
    private let action: () -> Void

    @Environment(\.aiePromptInputAttachKind) private var kind

    public init(action: @escaping () -> Void) {
        self.action = action
    }

    public var body: some View {
        Button(action: action) { AIEIcon(kind == .options ? .ellipsis : .plus) }
            .buttonStyle(.aie(.outline, size: .iconSm))
            .accessibilityLabel(kind == .options ? "Options" : "Attach files")
    }
}

/// Send, a spinner while submitted, or Stop while streaming.
public struct AIEPromptInputSubmitButton: View {
    private let submit: AIEPromptInputSubmit
    private let canSend: Bool
    private let onSend: () -> Void
    private let onStop: () -> Void

    public init(
        submit: AIEPromptInputSubmit,
        canSend: Bool,
        onSend: @escaping () -> Void,
        onStop: @escaping () -> Void
    ) {
        self.submit = submit
        self.canSend = canSend
        self.onSend = onSend
        self.onStop = onStop
    }

    public var body: some View {
        Button {
            switch submit {
            case .send: onSend()
            case .stop: onStop()
            case .sending: break
            }
        } label: {
            switch submit {
            case .send: AIEIcon(.arrowUp)
            case .sending: AIESpinner()
            case .stop: AIEIcon(.square)
            }
        }
        .buttonStyle(.aie(.primary, size: .iconSm))
        .disabled(submit == .sending || (submit == .send && !canSend))
        .accessibilityLabel(label)
    }

    private var label: String {
        switch submit {
        case .send: "Send"
        case .sending: "Sending"
        case .stop: "Stop"
        }
    }
}

// MARK: - Data view

/// A composer drawn from data. The attach button shows when `data.canAttach`;
/// it emits `aiux.composer.attach` and then calls `onAttach`.
public struct AIEPromptInputView: View {
    private let data: AIEPromptInputData
    private let onEvent: AIEEventHandler
    private let onAttach: (() -> Void)?

    @State private var draft: AIEPromptInputState

    public init(
        data: AIEPromptInputData,
        onEvent: @escaping AIEEventHandler = { _ in },
        onAttach: (() -> Void)? = nil
    ) {
        self.data = data
        self.onEvent = onEvent
        self.onAttach = onAttach
        _draft = State(initialValue: AIEPromptInputState(value: data.value))
    }

    public var body: some View {
        let presentation = AIEPromptInputPresentation(data: data)
        let disabled = data.disabled ?? false
        AIEPromptInput(
            text: Binding(
                get: { draft.text },
                set: { if let event = draft.edit($0) { onEvent(event) } }
            ),
            placeholder: presentation.placeholder,
            submit: presentation.submit,
            canSend: draft.canSend(data),
            disabled: disabled,
            onSend: { if let event = draft.send(data) { onEvent(event) } },
            onStop: { onEvent(AIEEvent("aiux.composer.cancel")) },
            attachments: {
                if let attachments = data.attachments, !attachments.isEmpty {
                    AIEPromptInputAttachments(attachments: attachments) { attachment in
                        onEvent(AIEEvent("aiux.composer.attachment.remove", [
                            "attachmentId": .string(attachment.id),
                        ]))
                    }
                    .disabled(disabled)
                }
            },
            actions: {
                if data.canAttach == true {
                    AIEPromptInputAttachButton {
                        onEvent(AIEEvent("aiux.composer.attach"))
                        onAttach?()
                    }
                    .disabled(disabled)
                }
                if let selector = data.modelSelector {
                    AIEModelSelectorView(data: selector, onEvent: onEvent)
                        .disabled(disabled)
                }
            }
        )
        .onChange(of: data.value) { _, value in draft.replace(with: value) }
        .aieSendHaptic(trigger: draft.sentCount)
    }
}
