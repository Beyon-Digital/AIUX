import SwiftUI

/// SPEC size: width of the popover behind a citation.
private let aieInlineCitationPopoverWidth: CGFloat = 288
/// Rule beside a quoted passage.
private let aieInlineCitationQuoteRule: CGFloat = 2

// MARK: - Presentation

/// Trigger label and source titles of a citation.
public struct AIEInlineCitationPresentation: Equatable, Sendable {
    /// "host" or "host +N"; nil when there is nothing to cite.
    public var label: String?

    public init(sources: [AIESourceData]) {
        guard let first = sources.first else { return }
        let name = Self.name(of: first)
        label = sources.count > 1 ? "\(name) +\(sources.count - 1)" : name
    }

    public init(data: AIEInlineCitationData) {
        self.init(sources: data.sources)
    }

    /// The host, or the title of a source without a URL, so the button always
    /// says what it cites.
    static func name(of source: AIESourceData) -> String {
        guard source.url.isEmpty else { return host(of: source.url) }
        let title = title(of: source)
        return title.isEmpty ? "Source" : title
    }

    /// Host name of a URL; the input itself when it has none.
    public static func host(of url: String) -> String {
        guard let host = URL(string: url)?.host(percentEncoded: false), !host.isEmpty else { return url }
        return host
    }

    /// The source's title, or its host name.
    public static func title(of source: AIESourceData) -> String {
        if let title = source.title, !title.isEmpty { return title }
        return host(of: source.url)
    }

    /// `aiux.citation.open` for one source.
    public static func openEvent(_ source: AIESourceData) -> AIEEvent {
        AIEEvent("aiux.citation.open", ["sourceId": .string(source.id), "url": .string(source.url)])
    }
}

// MARK: - Slots

/// A small button naming the cited host. Pressing it shows the sources in a
/// popover, or a sheet on compact width. Renders nothing without sources.
///
///     AIEInlineCitation(sources: sources) { source in open(source.url) }
public struct AIEInlineCitation: View {
    private let sources: [AIESourceData]
    private let onOpen: (AIESourceData) -> Void

    @State private var isPresented = false

    public init(sources: [AIESourceData], onOpen: @escaping (AIESourceData) -> Void) {
        self.sources = sources
        self.onOpen = onOpen
    }

    public var body: some View {
        if let label = AIEInlineCitationPresentation(sources: sources).label {
            AIEPopover(isPresented: $isPresented, width: aieInlineCitationPopoverWidth) {
                Text(label).lineLimit(1)
            } content: {
                VStack(alignment: .leading, spacing: AIESpace.s3) {
                    // Keyed by position: hosts may repeat a source id.
                    ForEach(Array(sources.enumerated()), id: \.offset) { _, source in
                        AIEInlineCitationSource(source: source) { onOpen(source) }
                    }
                }
            }
            .buttonStyle(.aie(.secondary, size: .xs))
            .accessibilityLabel("Source: \(label)")
            .aieInlineCitationTightHeight()
        }
    }
}

private extension View {
    /// Keeps the 44 pt touch target without spreading the lines of text around it.
    func aieInlineCitationTightHeight() -> some View {
        #if os(macOS)
        self
        #else
        padding(.vertical, -(44 - AIESize.controlXs) / 2)
        #endif
    }
}

/// One source: title that opens it, host name and quote.
public struct AIEInlineCitationSource: View {
    private let source: AIESourceData
    private let onOpen: () -> Void

    @AIEColors private var colors

    public init(source: AIESourceData, onOpen: @escaping () -> Void) {
        self.source = source
        self.onOpen = onOpen
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: AIESpace.s1) {
            Button(action: onOpen) {
                HStack(alignment: .top, spacing: AIESpace.s2) {
                    Text(source.title?.isEmpty == false
                        ? AIEInlineCitationPresentation.title(of: source)
                        : AIEInlineCitationPresentation.name(of: source))
                        .aieText(.sm, weight: .medium)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    AIEIcon(.arrowUpRight)
                }
                .foregroundStyle(colors.popoverForeground)
                .aieHitTarget()
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens the source")
            if !source.url.isEmpty {
                Text(AIEInlineCitationPresentation.host(of: source.url))
                    .aieText(.xs)
                    .foregroundStyle(colors.mutedForeground)
            }
            if let quote = source.quote, !quote.isEmpty {
                Text(quote)
                    .aieText(.sm)
                    .foregroundStyle(colors.mutedForeground)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, AIESpace.s3)
                    .overlay(alignment: .leading) {
                        Rectangle()
                            .fill(colors.border)
                            .frame(width: aieInlineCitationQuoteRule)
                            .accessibilityHidden(true)
                    }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Data view

/// A cited sentence drawn from data. The button follows the sentence, on the
/// same line when both fit.
public struct AIEInlineCitationView: View {
    private let data: AIEInlineCitationData
    private let onEvent: AIEEventHandler

    @AIEColors private var colors

    public init(data: AIEInlineCitationData, onEvent: @escaping AIEEventHandler = { _ in }) {
        self.data = data
        self.onEvent = onEvent
    }

    public var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: AIESpace.s2) {
                sentence.lineLimit(1)
                citation
            }
            VStack(alignment: .leading, spacing: AIESpace.s2) {
                sentence.fixedSize(horizontal: false, vertical: true)
                citation
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private var sentence: some View {
        if let text = data.text, !text.isEmpty {
            Text(text)
                .aieText(.sm)
                .foregroundStyle(colors.foreground)
        }
    }

    private var citation: some View {
        AIEInlineCitation(sources: data.sources) { source in
            onEvent(AIEInlineCitationPresentation.openEvent(source))
        }
    }
}
