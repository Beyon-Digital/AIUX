import SwiftUI
#if canImport(AIUXElements)
import AIUXElements
#endif

// MARK: - Conversation (plan §8, §14)
//
// `AIConversation` is the root renderer view: the session snapshot mapped to
// element data, shown in `AIEMessageScroller` (follows streaming output only
// while the reader is at the end; the user's message settles near the top).
// Two presentation modes (§14):
//   - `.fullscreen` — takes over the surface: context bar, message stream,
//     suggestions and composer pinned at the bottom (on iOS 26 a glass
//     composer that the stream scrolls under; `.aieComposerStyle(.solid)`
//     turns it off).
//   - `.embedded`   — message stream and suggestions for embedding in host
//                     chrome (the host may place its own `AIComposer`).
//
// The view is driven by an `AIUXSessionStore` and emits actions via the
// `aiuxAction` environment — it holds no business logic.

/// Presentation mode for `AIConversation` (§14).
public enum AIUXConversationMode: String, Sendable {
    /// Owns the whole surface: context bar + stream + composer.
    case fullscreen
    /// Stream only, for embedding inside host layout.
    case embedded
}

/// The AIUX conversation surface.
public struct AIConversation: View {
    @ObservedObject public var store: AIUXSessionStore

    @Environment(\.aiuxTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.aiuxAction) private var emit
    @Environment(\.aiuxRemoteURLPolicy) private var remoteURLPolicy

    public var mode: AIUXConversationMode
    /// Optional override for the composer's placeholder text.
    public var composerPlaceholder: String
    /// Text this session's composer starts with. Read once per session, so a
    /// host may store drafts from `aiux.composer.change` and pass them back.
    public var defaultDraft: String?
    /// Whether the composer renders in fullscreen mode (default true).
    public var showsComposer: Bool
    /// Composer toolbar customization (built-ins + custom tools).
    public var composerToolbar: AIUXComposerToolbar

    public init(
        store: AIUXSessionStore,
        mode: AIUXConversationMode = .fullscreen,
        composerPlaceholder: String = "Message…",
        defaultDraft: String? = nil,
        showsComposer: Bool = true,
        composerToolbar: AIUXComposerToolbar = .default
    ) {
        self.store = store
        self.mode = mode
        self.composerPlaceholder = composerPlaceholder
        self.defaultDraft = defaultDraft
        self.showsComposer = showsComposer
        self.composerToolbar = composerToolbar
    }

    public var body: some View {
        let elementTheme = theme.elementTheme
        let palette = colorScheme == .dark ? elementTheme.dark : elementTheme.light
        let model = AIUXChatMapping.chatModel(from: store.snapshot, allowsImageURL: remoteURLPolicy)
        let presentation = AIUXConversationPresentation(model: model)

        let composer = mode == .fullscreen && showsComposer

        VStack(spacing: 0) {
            if mode == .fullscreen, !store.snapshot.context.isEmpty {
                AIContextBar(entities: store.snapshot.context)
            }

            Group {
                if store.snapshot.messages.isEmpty, let error = store.lastError {
                    centered { errorState(error) }
                } else if presentation.isEmpty {
                    centered { emptyState }
                } else {
                    AIEMessageScroller(
                        items: presentation.rows,
                        configuration: AIEScrollerConfiguration(defaultPosition: .lastAnchor),
                        isAnchor: { $0.isAnchor }
                    ) { row in
                        AIUXConversationRowView(row: row, model: model)
                    }
                    // Another session opens with fresh scroll state.
                    .id(ObjectIdentifier(store))
                    .scrollDismissesKeyboard(.interactively)
                }
            }
            .aieComposerDock {
                if composer { footer(presentation, model: model) }
            }

            if !composer { footer(presentation, model: model) }
        }
        .background(palette.background)
        .foregroundStyle(palette.foreground)
        .aieTheme(elementTheme)
        // Republish the resolved entity index to every child view.
        .environment(\.aiuxRenderModel, store.renderModel)
    }

    // MARK: - Footer

    @ViewBuilder
    private func footer(_ presentation: AIUXConversationPresentation, model: AIUXChatModel) -> some View {
        let composer = mode == .fullscreen && showsComposer
        if composer || !presentation.suggestions.isEmpty {
            VStack(spacing: 0) {
                if !presentation.suggestions.isEmpty {
                    AIESuggestionView(
                        data: AIESuggestionData(suggestions: presentation.suggestions),
                        onEvent: {
                            let event = model.chat.messages.last?.aieTaggingSuggestion($0) ?? $0
                            emit(AIUXAction(event: event, snapshot: store.snapshot))
                        }
                    )
                    .padding(.horizontal, AIESpace.s4)
                    .padding(.top, AIESpace.s2)
                }
                if composer {
                    // The draft belongs to one session.
                    liveComposer(model)
                        .id(ObjectIdentifier(store))
                }
            }
            .frame(maxWidth: AIESize.column)
            .frame(maxWidth: .infinity)
        }
    }

    private func liveComposer(_ model: AIUXChatModel) -> AIComposer {
        var composer = AIComposer(
            runActive: model.chat.status == .streaming,
            placeholder: composerPlaceholder,
            toolbar: composerToolbar,
            defaultDraft: defaultDraft
        )
        composer.canAttach = model.chat.input?.canAttach ?? true
        return composer
    }

    // MARK: - Empty and error states

    private func centered(@ViewBuilder _ content: () -> some View) -> some View {
        VStack(spacing: AIESpace.s2, content: content)
            .multilineTextAlignment(.center)
            .padding(AIESpace.s6)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// Backend/dispatch failure with nothing rendered — surface it instead
    /// of a misleading empty conversation (the store keeps the error; hosts
    /// decide on recovery).
    private func errorState(_ error: AIUXStoreError) -> some View {
        let colors = theme.colors(for: colorScheme)
        return VStack(spacing: AIESpace.s2) {
            AIEIcon(.circleAlert, size: AIESize.iconLg)
                .foregroundStyle(colors.destructive)
            Text("Couldn't load the conversation")
                .aieText(.xl, weight: .semibold)
            Text(error.localizedDescription)
                .aieText(.sm)
                .foregroundStyle(colors.muted)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Conversation error: \(error.localizedDescription)")
    }

    private var emptyState: some View {
        let colors = theme.colors(for: colorScheme)
        return VStack(spacing: AIESpace.s2) {
            Text(store.snapshot.session?.title ?? "Start a conversation")
                .aieText(.xl, weight: .semibold)
            Text("Send a message to begin.")
                .aieText(.sm)
                .foregroundStyle(colors.muted)
        }
        .accessibilityElement(children: .combine)
    }
}
