import AIUXElements
import SwiftUI

/// `UserDefaults` reads `-key value` launch arguments.
struct GalleryLaunch {
    var element: GalleryElement?
    var dark: Bool?
    var caseName: String?

    init(defaults: UserDefaults = .standard) {
        element = defaults.string(forKey: "element").flatMap(GalleryElement.init(rawValue:))
        dark = defaults.string(forKey: "theme").map { $0 == "dark" }
        caseName = defaults.string(forKey: "case")
    }
}

/// The element list. The demo app (`../../Demo`) hosts it as a tab.
struct GalleryRootView: View {
    private let launch: GalleryLaunch
    /// False when the host app sets the appearance.
    private let ownsAppearance: Bool

    @State private var path: [GalleryElement]
    /// Nil follows the system.
    @State private var dark: Bool?
    @Environment(\.colorScheme) private var systemScheme

    init(launch: GalleryLaunch, ownsAppearance: Bool = true) {
        self.launch = launch
        self.ownsAppearance = ownsAppearance
        _path = State(initialValue: launch.element.map { [$0] } ?? [])
        _dark = State(initialValue: launch.dark)
    }

    private var isDark: Bool { dark ?? (systemScheme == .dark) }

    var body: some View {
        NavigationStack(path: $path) {
            GalleryList()
                .toolbar { themeButton }
                .navigationDestination(for: GalleryElement.self) { element in
                    GalleryElementScreen(
                        element: element,
                        caseName: element == launch.element ? launch.caseName : nil
                    )
                    .toolbar { themeButton }
                }
        }
        .preferredColorScheme(ownsAppearance ? dark.map { $0 ? .dark : .light } : nil)
    }

    @ToolbarContentBuilder private var themeButton: some ToolbarContent {
        if ownsAppearance {
            ToolbarItem(placement: .topBarTrailing) {
                Button(isDark ? "Light" : "Dark") { dark = !isDark }
                    .accessibilityLabel(isDark ? "Switch to light theme" : "Switch to dark theme")
            }
        }
    }
}

private struct GalleryList: View {
    @AIEColors private var colors

    var body: some View {
        List(GalleryElement.allCases) { element in
            NavigationLink(value: element) {
                Text(element.title)
                    .aieText(.base)
                    .foregroundStyle(colors.foreground)
            }
            .listRowBackground(colors.background)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(colors.background)
        .navigationTitle("AIUX elements")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct GalleryElementScreen: View {
    let element: GalleryElement
    let caseName: String?

    @State private var lastEvent: String?
    /// The chat case on screen.
    @State private var chatCase: String?
    @AIEColors private var colors

    var body: some View {
        Group {
            if element == .chat {
                chat
            } else {
                cases
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) { header }
        .background(colors.background)
        .navigationTitle(element.title)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func record(_ event: AIEEvent) {
        let payload = AIEJSONValue.object(event.payload)
        let compact = JSONEncoder()
        compact.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let json = (try? compact.encode(payload)).map { String(decoding: $0, as: UTF8.self) } ?? ""
        lastEvent = "\(event.action) \(json)"
    }

    /// The event log line and, for chat, the case picker.
    private var header: some View {
        VStack(spacing: 0) {
            Text(lastEvent ?? "No events yet")
                .aieText(.xs, monospaced: true)
                .foregroundStyle(colors.mutedForeground)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, AIESpace.s4)
                .padding(.vertical, AIESpace.s1)
                .accessibilityLabel("Last event")
                .accessibilityValue(lastEvent ?? "None")
            if element == .chat { chatPicker }
            Rectangle().fill(colors.border).frame(height: 1)
        }
        .background(colors.background)
    }

    // MARK: - Chat

    private var chatCases: Result<[(name: String, data: AIEChatData)], Error> {
        Result { try GalleryFixtures.load("chat", of: AIEChatData.self) }
    }

    private func selectedChatCase(
        in cases: [(name: String, data: AIEChatData)]
    ) -> (name: String, data: AIEChatData)? {
        let wanted = chatCase ?? caseName ?? "conversation"
        return cases.first { $0.name == wanted } ?? cases.first
    }

    @ViewBuilder private var chatPicker: some View {
        if case .success(let cases) = chatCases {
            let selected = selectedChatCase(in: cases)?.name
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: AIESpace.s2) {
                        ForEach(cases, id: \.name) { item in
                            Button(GalleryFixtures.caption(item.name)) { chatCase = item.name }
                                .buttonStyle(.aie(item.name == selected ? .secondary : .ghost, size: .sm))
                                .accessibilityAddTraits(item.name == selected ? .isSelected : [])
                                .id(item.name)
                        }
                    }
                    .padding(.horizontal, AIESpace.s4)
                    .padding(.vertical, AIESpace.s1)
                }
                .aieScrollFade(.horizontal)
                .onAppear { proxy.scrollTo(selected) }
            }
        }
    }

    @ViewBuilder private var chat: some View {
        switch chatCases {
        case .success(let cases):
            if let selected = selectedChatCase(in: cases) {
                AIEChatView(data: selected.data, onEvent: record)
                    // Each case is its own conversation.
                    .id(selected.name)
            }
        case .failure(let error):
            GalleryFailure(error: error)
        }
    }

    // MARK: - Case list

    @ViewBuilder private var cases: some View {
        switch Result(catching: { try element.cases() }) {
        case .success(let cases):
            ScrollViewReader { proxy in
                ScrollView {
                    // Not lazy, so open and pressed state stays while scrolling between cases.
                    VStack(alignment: .leading, spacing: AIESpace.s6) {
                        ForEach(cases) { item in
                            VStack(alignment: .leading, spacing: AIESpace.s2) {
                                Text(GalleryFixtures.caption(item.name))
                                    .aieText(.xs, weight: .medium)
                                    .foregroundStyle(colors.mutedForeground)
                                    .accessibilityAddTraits(.isHeader)
                                item.view(record)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .id(item.name)
                        }
                    }
                    .frame(maxWidth: AIESize.column, alignment: .leading)
                    .padding(AIESpace.s4)
                    .frame(maxWidth: .infinity)
                }
                .scrollDismissesKeyboard(.interactively)
                .task {
                    guard let caseName else { return }
                    // One frame for the cases to be laid out.
                    try? await Task.sleep(for: .milliseconds(100))
                    proxy.scrollTo(caseName, anchor: .top)
                }
            }
            .foregroundStyle(colors.foreground)
        case .failure(let error):
            GalleryFailure(error: error)
        }
    }
}

private struct GalleryFailure: View {
    let error: Error

    @AIEColors private var colors

    var body: some View {
        ScrollView {
            Text("Fixtures failed to load: \(String(describing: error))")
                .aieText(.sm)
                .foregroundStyle(colors.destructive)
                .padding(AIESpace.s4)
        }
    }
}
