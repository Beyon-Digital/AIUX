import SwiftUI

// MARK: - Presentation

/// The sources a reply used, one per URL, and the trigger title.
public struct AIESourcesPresentation: Equatable, Sendable {
    /// One row per URL: the first source with a given URL wins.
    public var sources: [AIESourceData]
    /// Closed unless the data opens it.
    public var automaticallyOpen: Bool

    public init(data: AIESourcesData) {
        sources = Self.unique(data.sources)
        automaticallyOpen = data.defaultOpen ?? false
    }

    /// "Used 1 source" or "Used N sources".
    public var title: String {
        "Used \(sources.count) \(sources.count == 1 ? "source" : "sources")"
    }

    public static func unique(_ sources: [AIESourceData]) -> [AIESourceData] {
        var seen = Set<String>()
        return sources.filter { seen.insert(key(for: $0)).inserted }
    }

    /// A row's identity: its URL, or its id when it has none.
    static func key(for source: AIESourceData) -> String {
        source.url.isEmpty ? "id:\(source.id)" : source.url
    }

    /// The title, or the host when there is no title.
    public static func label(for source: AIESourceData) -> String {
        if let title = source.title, !title.isEmpty { return title }
        return URL(string: source.url)?.host() ?? source.url
    }

    /// Emitted when a row is pressed. The host opens the URL.
    public static func event(for source: AIESourceData) -> AIEEvent {
        AIEEvent("aiux.citation.open", [
            "sourceId": .string(source.id),
            "url": .string(source.url),
        ])
    }
}

private extension AIESourceData {
    var aieRowKey: String { AIESourcesPresentation.key(for: self) }
}

// MARK: - Slots

/// One source row: globe, label, trailing arrow.
private struct AIESourceRow: View {
    let source: AIESourceData
    let onPress: () -> Void

    @AIEColors private var colors

    var body: some View {
        Button(action: onPress) {
            HStack(spacing: AIESpace.s2) {
                AIEIcon(.globe)
                Text(AIESourcesPresentation.label(for: source))
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)
                AIEIcon(.arrowUpRight)
            }
            .aieText(.sm)
            .foregroundStyle(colors.mutedForeground)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(.aie(.ghost, size: .sm))
    }
}

// MARK: - Data view

/// Sources drawn from data. Renders nothing when there are none.
///
///     AIESourcesView(data: AIESourcesData(sources: [source]), onEvent: handle)
public struct AIESourcesView: View {
    private let data: AIESourcesData
    private let onEvent: AIEEventHandler

    public init(data: AIESourcesData, onEvent: @escaping AIEEventHandler = { _ in }) {
        self.data = data
        self.onEvent = onEvent
    }

    public var body: some View {
        let presentation = AIESourcesPresentation(data: data)
        if !presentation.sources.isEmpty {
            AIETraceCollapsible(
                automaticOpen: presentation.automaticallyOpen,
                icon: .globe,
                title: presentation.title
            ) {
                VStack(alignment: .leading, spacing: AIESpace.s1) {
                    ForEach(presentation.sources, id: \.aieRowKey) { source in
                        AIESourceRow(source: source) {
                            onEvent(AIESourcesPresentation.event(for: source))
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}
