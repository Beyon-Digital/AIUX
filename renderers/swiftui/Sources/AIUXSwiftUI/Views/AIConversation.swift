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
// A host that draws its own chrome over the conversation (a see-through
// navigation bar, a floating composer) gives the covered distance as
// `topInset` / `bottomInset`: messages scroll under it and can be scrolled
// clear of it.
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
    /// Footer actions offered under messages; nil shows none.
    public var messageActions: AIUXMessageActions?
    /// Whether the composer renders in fullscreen mode (default true).
    public var showsComposer: Bool
    /// Composer toolbar customization (built-ins + custom tools).
    public var composerToolbar: AIUXComposerToolbar
    /// How far the host's own chrome covers the top of this view, in points
    /// from the view's edge. A number takes that edge over from the system
    /// safe area, so include a status bar the chrome spans; nil (default)
    /// leaves the edge to the system.
    public var topInset: CGFloat?
    /// The same for the bottom edge, for example under a floating composer.
    /// Include a home indicator the chrome spans. The keyboard is not counted.
    public var bottomInset: CGFloat?

    public init(
        store: AIUXSessionStore,
        mode: AIUXConversationMode = .fullscreen,
        composerPlaceholder: String = "Message…",
        defaultDraft: String? = nil,
        messageActions: AIUXMessageActions? = nil,
        showsComposer: Bool = true,
        composerToolbar: AIUXComposerToolbar = .default,
        topInset: CGFloat? = nil,
        bottomInset: CGFloat? = nil
    ) {
        self.store = store
        self.mode = mode
        self.composerPlaceholder = composerPlaceholder
        self.defaultDraft = defaultDraft
        self.messageActions = messageActions
        self.showsComposer = showsComposer
        self.composerToolbar = composerToolbar
        self.topInset = topInset
        self.bottomInset = bottomInset
    }

    /// A usable inset: nil stays nil, and anything that is no distance is none.
    static func covered(_ inset: CGFloat?) -> CGFloat? {
        inset.map { $0.isFinite ? max(0, $0) : 0 }
    }

    public var body: some View {
        let elementTheme = theme.elementTheme
        let palette = colorScheme == .dark ? elementTheme.dark : elementTheme.light
        let model = offering(AIUXChatMapping.chatModel(from: store.snapshot, allowsImageURL: remoteURLPolicy))
        let presentation = AIUXConversationPresentation(model: model)

        let composer = mode == .fullscreen && showsComposer
        let top = Self.covered(topInset)
        let bottom = Self.covered(bottomInset)
        // Over a covered bottom edge the suggestions float with the messages
        // passing behind them, instead of ending the list.
        let floatsSuggestions = !composer && bottom != nil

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
            .aieFloatingDock {
                if floatsSuggestions { footer(presentation, model: model) }
            }

            if !composer && !floatsSuggestions { footer(presentation, model: model) }
        }
        .modifier(AIUXHostInsets(top: top, bottom: bottom))
        .background(palette.background)
        .foregroundStyle(palette.foreground)
        .aieTheme(elementTheme)
        // Republish the resolved entity index to every child view.
        .environment(\.aiuxRenderModel, store.renderModel)
    }

    private func offering(_ model: AIUXChatModel) -> AIUXChatModel {
        var offered = model
        messageActions?.apply(to: &offered)
        return offered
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

/// Hands the edges a host covers over to the host: the system safe area is
/// dropped there and the covered distance takes its place, so it is counted
/// once however the view is embedded. Content scrolls under the distance. The
/// keyboard's safe area stays.
private struct AIUXHostInsets: ViewModifier {
    let top: CGFloat?
    let bottom: CGFloat?

    private var taken: Edge.Set {
        var edges: Edge.Set = []
        if top != nil { edges.insert(.top) }
        if bottom != nil { edges.insert(.bottom) }
        return edges
    }

    func body(content: Content) -> some View {
        bars(content).ignoresSafeArea(.container, edges: taken)
    }

    @ViewBuilder
    private func bars(_ content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, macOS 26.0, *) {
            // A bar gets the system's scroll edge effect under it, which keeps
            // the host's chrome readable without a solid backing.
            content
                .scrollEdgeEffectStyle(.soft, for: .vertical)
                .safeAreaBar(edge: .top, spacing: 0) { room(top) }
                .safeAreaBar(edge: .bottom, spacing: 0) { room(bottom) }
        } else {
            plain(content)
        }
        #else
        plain(content)
        #endif
    }

    private func plain(_ content: Content) -> some View {
        content
            .safeAreaInset(edge: .top, spacing: 0) { room(top) }
            .safeAreaInset(edge: .bottom, spacing: 0) { room(bottom) }
    }

    private func room(_ height: CGFloat?) -> some View {
        Color.clear
            .frame(height: height ?? 0)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
