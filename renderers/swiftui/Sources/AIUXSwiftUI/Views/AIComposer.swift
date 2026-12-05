import SwiftUI
#if canImport(AIUXElements)
import AIUXElements
#endif

// MARK: - Composer (plan §8)
//
// `AIComposer` is the prompt-input element plus the toolbar: send / cancel /
// attach / tools / dictate / voice / custom tools. It never acts itself — send
// emits `aiux.composer.send` with `{text, attachmentIds}`, stop emits
// `aiux.composer.cancel`, typing emits `aiux.composer.change`, and the
// affordances emit `aiux.composer.attach` / `.tools` / `.dictate` / `.voice`
// (the host owns each picker or mode).

/// The message composer: a growing text area above a row of controls, with a
/// trailing send button that becomes Stop while a run is active.
public struct AIComposer: View {
    @Environment(\.aiuxTheme) private var theme
    @Environment(\.aiuxAction) private var emit

    /// Whether a run is active (the submit button stops it).
    public var runActive: Bool
    /// Placeholder text.
    public var placeholder: String
    /// Which controls render + custom tools appended to the row.
    public var toolbar: AIUXComposerToolbar
    /// The session allows uploads; set by `AIConversation`.
    var canAttach = true

    @State private var draft: AIEPromptInputState

    public init(
        runActive: Bool = false,
        placeholder: String = "Message…",
        toolbar: AIUXComposerToolbar = .default,
        defaultDraft: String? = nil
    ) {
        // `State` keeps the first value, so later ones never undo typing.
        _draft = State(initialValue: AIEPromptInputState(value: defaultDraft))
        self.runActive = runActive
        self.placeholder = placeholder
        self.toolbar = toolbar
    }

    public var body: some View {
        let data = AIEPromptInputData(placeholder: placeholder, status: runActive ? .streaming : .ready)
        AIEPromptInput(
            text: Binding(
                get: { draft.text },
                set: { if let event = draft.edit($0) { send(event) } }
            ),
            placeholder: placeholder,
            submit: AIEPromptInputPresentation(data: data).submit,
            canSend: draft.canSend(data),
            onSend: { if let event = draft.send(data) { send(event) } },
            onStop: { emit(AIUXAction(id: AIUXAction.composerCancel)) },
            actions: { controls }
        )
        .padding(.horizontal, AIESpace.s4)
        .padding(.top, AIESpace.s2)
        .padding(.bottom, AIESpace.s3)
        .aieTheme(theme.composerElementTheme)
        .aieSendHaptic(trigger: draft.sentCount)
    }

    @ViewBuilder private var controls: some View {
        if toolbar.attach && canAttach {
            AIEPromptInputAttachButton {
                emit(AIUXAction(id: AIUXAction.composerAttach))
            }
        }
        if toolbar.tools {
            control("Tools", action: AIUXAction.composerTools) { AIEIcon(.wrench) }
        }
        if toolbar.dictate {
            control("Dictate", action: AIUXAction.composerDictate) { AIEIcon(.mic) }
        }
        ForEach(toolbar.extra) { tool in
            control(tool.accessibilityLabel, action: tool.id) { Image(systemName: tool.systemImage) }
        }
        if toolbar.voice && !runActive && draft.text.isEmpty {
            // The element icon set has no waveform.
            control("Voice mode", action: AIUXAction.composerVoice) { Image(systemName: "waveform") }
        }
    }

    private func control(
        _ label: String,
        action: String,
        @ViewBuilder icon: () -> some View
    ) -> some View {
        Button {
            emit(AIUXAction(id: action))
        } label: {
            icon()
        }
        .buttonStyle(.aie(.ghost, size: .iconSm))
        .accessibilityLabel(label)
    }

    private func send(_ event: AIEEvent) {
        emit(AIUXAction(event: event, snapshot: AIUXSnapshot()))
    }
}
