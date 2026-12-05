import SwiftUI

public extension EnvironmentValues {
    /// Body size of `AIEMarkdown`.
    @Entry var aieMarkdownTextStyle: AIETextStyle = .sm
    /// Draws `AIEMarkdown` in the muted foreground (reasoning, task detail).
    @Entry var aieMarkdownMuted: Bool = false
}

extension EnvironmentValues {
    /// The citation ids that have something to show; nil means every id.
    @Entry var aieMarkdownCitationIDs: Set<String>? = nil
}

public extension View {
    func aieMarkdownStyle(_ textStyle: AIETextStyle = .sm, muted: Bool = false) -> some View {
        environment(\.aieMarkdownTextStyle, textStyle).environment(\.aieMarkdownMuted, muted)
    }
}

/// Native markdown. `streaming` repairs half-typed syntax in the last block.
///
/// Only http, https, mailto and `aiux-cite` links are tappable; taps are handed
/// to `onLink` and never opened here. With `citation`, `aiux-cite:<id>` links
/// are replaced inline by the returned view.
public struct AIEMarkdown: View {
    private let text: String
    private let streaming: Bool
    private let onLink: (URL) -> Void
    private let citation: ((String) -> AnyView)?

    public init(
        _ text: String,
        streaming: Bool = false,
        onLink: @escaping (URL) -> Void = { _ in },
        citation: ((String) -> AnyView)? = nil
    ) {
        self.text = text
        self.streaming = streaming
        self.onLink = onLink
        self.citation = citation
    }

    public var body: some View {
        AIEMarkdownBlocks(
            blocks: AIEMarkdownParser.parse(text, streaming: streaming),
            citation: citation
        )
        .frame(maxWidth: .infinity, alignment: .leading)
        .environment(\.openURL, OpenURLAction { url in
            if aieIsSafeMarkdownLink(url) { onLink(url) }
            return .handled
        })
    }
}

private struct AIEMarkdownBlocks: View {
    let blocks: [AIEMarkdownBlock]
    let citation: ((String) -> AnyView)?
    var spacing: CGFloat = AIESpace.s3

    var body: some View {
        VStack(alignment: .leading, spacing: spacing) {
            ForEach(blocks) { block in
                AIEMarkdownBlockView(kind: block.kind, citation: citation)
            }
        }
    }
}

private struct AIEMarkdownBlockView: View {
    let kind: AIEMarkdownBlock.Kind
    let citation: ((String) -> AnyView)?

    @AIEColors private var colors
    @Environment(\.aieMarkdownTextStyle) private var textStyle
    @Environment(\.aieMarkdownMuted) private var muted

    private var foreground: Color { muted ? colors.mutedForeground : colors.foreground }

    var body: some View {
        switch kind {
        case .paragraph(let text):
            inline(text, style: textStyle)
        case .heading(let level, let text):
            inline(text, style: headingStyle(level), weight: .semibold)
                .accessibilityAddTraits(.isHeader)
                .accessibilityHeading(headingLevel(level))
                .padding(.top, AIESpace.s1)
        case .code(let language, let code):
            AIECodeBlock(code: code, language: language, title: language)
        case .quote(let blocks):
            AIEMarkdownBlocks(blocks: blocks, citation: citation)
                .environment(\.aieMarkdownMuted, true)
                .padding(.leading, AIESpace.s4)
                .overlay(alignment: .leading) {
                    Rectangle().fill(colors.border).frame(width: 2).accessibilityHidden(true)
                }
        case .list(let ordered, let items):
            list(ordered: ordered, items: items)
        case .table(let table):
            tableView(table)
        case .rule:
            Rectangle().fill(colors.border).frame(height: 1).accessibilityHidden(true)
        }
    }

    private func inline(_ text: AttributedString, style: AIETextStyle,
                        weight: Font.Weight = .regular) -> some View {
        AIEMarkdownInline(text: text, style: style, weight: weight, color: foreground, citation: citation)
    }

    private func headingStyle(_ level: Int) -> AIETextStyle {
        switch level {
        case 1: .xl
        case 2: .lg
        case 3: .base
        default: .sm
        }
    }

    private func headingLevel(_ level: Int) -> AccessibilityHeadingLevel {
        switch level {
        case 1: .h1
        case 2: .h2
        case 3: .h3
        case 4: .h4
        case 5: .h5
        default: .h6
        }
    }

    private func list(ordered: Bool, items: [AIEMarkdownListItem]) -> some View {
        let widest = items.map { String($0.ordinal).count }.max() ?? 1
        return VStack(alignment: .leading, spacing: AIESpace.s1) {
            ForEach(items) { item in
                HStack(alignment: .firstTextBaseline, spacing: AIESpace.s2) {
                    marker(item, ordered: ordered, digits: widest)
                    AIEMarkdownBlocks(blocks: item.blocks, citation: citation, spacing: AIESpace.s1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    @ViewBuilder
    private func marker(_ item: AIEMarkdownListItem, ordered: Bool, digits: Int) -> some View {
        if let checked = item.checked {
            ZStack {
                AIEIcon(.square)
                if checked { AIEIcon(.check, size: AIESpace.s3) }
            }
            .foregroundStyle(colors.mutedForeground)
            // Sits on the first line of text.
            .alignmentGuide(.firstTextBaseline) { $0[.bottom] - $0.height * 0.2 }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(checked ? "Completed" : "Not completed")
        } else if ordered {
            Text(verbatim: String(repeating: "0", count: digits) + ".")
                .hidden()
                .overlay(alignment: .trailing) { Text(verbatim: "\(item.ordinal).").fixedSize() }
                .aieText(textStyle)
                .monospacedDigit()
                .foregroundStyle(colors.mutedForeground)
        } else {
            Text(verbatim: "\u{2022}")
                .aieText(textStyle)
                .foregroundStyle(colors.mutedForeground)
                .frame(minWidth: AIESpace.s3)
                .accessibilityHidden(true)
        }
    }

    private func tableView(_ table: AIEMarkdownTable) -> some View {
        ScrollView(.horizontal) {
            Grid(alignment: .topLeading, horizontalSpacing: AIESpace.s4, verticalSpacing: 0) {
                GridRow {
                    ForEach(table.header.indices, id: \.self) { column in
                        cell(table.header[column], weight: .medium)
                            .gridColumnAlignment(alignment(table.alignments[column]))
                            .accessibilityAddTraits(.isHeader)
                    }
                }
                ForEach(table.rows.indices, id: \.self) { row in
                    Rectangle().fill(colors.border).frame(height: 1)
                        .gridCellUnsizedAxes(.horizontal)
                        .accessibilityHidden(true)
                    GridRow {
                        ForEach(table.rows[row].indices, id: \.self) { column in
                            cell(table.rows[row][column], weight: .regular)
                        }
                    }
                }
            }
            .monospacedDigit()
        }
        .defaultScrollAnchor(.topLeading)
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
    }

    private func cell(_ text: AttributedString, weight: Font.Weight) -> some View {
        AIEMarkdownCappedWidth(maxWidth: 280) {
            inline(text, style: textStyle, weight: weight)
        }
        .padding(.vertical, AIESpace.s2)
    }

    private func alignment(_ value: AIEMarkdownTable.Alignment) -> HorizontalAlignment {
        switch value {
        case .leading: .leading
        case .center: .center
        case .trailing: .trailing
        }
    }
}

/// One run of inline content: a single `Text`, or a wrapping row of words and
/// citation views when it holds citations.
private struct AIEMarkdownInline: View {
    let text: AttributedString
    let style: AIETextStyle
    let weight: Font.Weight
    let color: Color
    let citation: ((String) -> AnyView)?

    @Environment(\.aieTheme) private var theme
    @AIEColors private var colors
    @ScaledMetric private var scale: CGFloat = 1
    @Environment(\.aieMarkdownCitationIDs) private var citationIDs

    var body: some View {
        let content = styled()
        if let citation, content.runs.contains(where: { $0.link.flatMap(aieCitationID) != nil }) {
            let units = aieMarkdownUnits(content)
            AIEMarkdownFlow(spacing: style.size * 0.28 * scale, lineSpacing: AIESpace.s1) {
                ForEach(units.indices, id: \.self) { index in
                    HStack(alignment: .firstTextBaseline, spacing: 0) {
                        ForEach(units[index].indices, id: \.self) { part in
                            switch units[index][part] {
                            case .text(let word): label(word)
                            case .citation(let id): citation(id)
                            }
                        }
                    }
                }
            }
        } else {
            label(content)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func label(_ value: AttributedString) -> some View {
        Text(value)
            .aieText(style, weight: weight)
            .foregroundStyle(color)
            .tint(color)
    }

    private func styled() -> AttributedString {
        let source = citation == nil ? text : aieMarkdownPlainCitations(text, known: citationIDs)
        var result = source
        let size = style.size * scale
        for run in source.runs {
            let intent = run.inlinePresentationIntent ?? []
            if run.link != nil { result[run.range].foregroundColor = colors.foreground }
            if intent.contains(.code) {
                result[run.range].backgroundColor = colors.muted
                if theme.fonts.mono != nil {
                    result[run.range].font = theme.fonts.font(style, size: size, weight: weight, monospaced: true)
                }
            }
            // Strong text is semibold, the heaviest weight in the type scale.
            if intent.contains(.stronglyEmphasized) {
                var font = theme.fonts.font(style, size: size, weight: .semibold,
                                            monospaced: intent.contains(.code))
                if intent.contains(.emphasized) { font = font.italic() }
                result[run.range].inlinePresentationIntent = nil
                result[run.range].font = font
            }
        }
        return result
    }
}

/// Citations with nothing to show keep their link text, as plain text.
func aieMarkdownPlainCitations(_ text: AttributedString, known: Set<String>?) -> AttributedString {
    guard let known else { return text }
    var result = text
    for run in text.runs {
        if let id = run.link.flatMap(aieCitationID), !known.contains(id) {
            result[run.range].link = nil
        }
    }
    return result
}

enum AIEMarkdownPiece {
    case text(AttributedString)
    case citation(String)
}

/// Splits text at spaces into units that must stay on one line. A citation's
/// label is replaced by its id; adjacent runs with the same id count once.
func aieMarkdownUnits(_ text: AttributedString) -> [[AIEMarkdownPiece]] {
    var units: [[AIEMarkdownPiece]] = []
    var unit: [AIEMarkdownPiece] = []
    var previousCitation: String?
    func endUnit() {
        if !unit.isEmpty { units.append(unit) }
        unit = []
    }
    for run in text.runs {
        if let id = run.link.flatMap(aieCitationID) {
            if id != previousCitation { unit.append(.citation(id)) }
            previousCitation = id
            continue
        }
        previousCitation = nil
        var start = run.range.lowerBound
        var index = start
        while index < run.range.upperBound {
            let next = text.characters.index(after: index)
            if text.characters[index].isWhitespace {
                if start < index { unit.append(.text(AttributedString(text[start..<index]))) }
                endUnit()
                start = next
            }
            index = next
        }
        if start < run.range.upperBound {
            unit.append(.text(AttributedString(text[start..<run.range.upperBound])))
        }
    }
    endUnit()
    return units
}

/// Wrapping rows aligned on the first text baseline.
private struct AIEMarkdownFlow: Layout {
    var spacing: CGFloat
    var lineSpacing: CGFloat

    private struct Row {
        var items: [(index: Int, x: CGFloat, size: ViewDimensions)] = []
        var width: CGFloat = 0
        var ascent: CGFloat = 0
        var descent: CGFloat = 0
    }

    private func rows(_ width: CGFloat, _ subviews: Subviews) -> [Row] {
        var rows = [Row()]
        for index in subviews.indices {
            let size = subviews[index].dimensions(in: ProposedViewSize(
                width: width.isFinite ? width : nil, height: nil))
            var x = rows[rows.count - 1].items.isEmpty ? 0 : rows[rows.count - 1].width + spacing
            if x + size.width > width, !rows[rows.count - 1].items.isEmpty {
                rows.append(Row())
                x = 0
            }
            let baseline = size[.firstTextBaseline]
            rows[rows.count - 1].items.append((index, x, size))
            rows[rows.count - 1].width = x + size.width
            rows[rows.count - 1].ascent = max(rows[rows.count - 1].ascent, baseline)
            rows[rows.count - 1].descent = max(rows[rows.count - 1].descent, size.height - baseline)
        }
        return rows
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = rows(proposal.width ?? .infinity, subviews)
        let height = rows.reduce(0) { $0 + $1.ascent + $1.descent }
            + lineSpacing * CGFloat(rows.count - 1)
        return CGSize(width: rows.map(\.width).max() ?? 0, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(bounds.width, subviews) {
            for item in row.items {
                subviews[item.index].place(
                    at: CGPoint(x: bounds.minX + item.x, y: y + row.ascent - item.size[.firstTextBaseline]),
                    anchor: .topLeading,
                    proposal: ProposedViewSize(width: item.size.width, height: item.size.height))
            }
            y += row.ascent + row.descent + lineSpacing
        }
    }
}

/// Lets a table cell take its natural width up to `maxWidth`, then wrap.
private struct AIEMarkdownCappedWidth: Layout {
    var maxWidth: CGFloat

    private func proposal(_ subview: LayoutSubview) -> ProposedViewSize {
        ProposedViewSize(width: min(subview.sizeThatFits(.unspecified).width, maxWidth), height: nil)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        subviews.first.map { $0.sizeThatFits(self.proposal($0)) } ?? .zero
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first.map { $0.place(at: bounds.origin, anchor: .topLeading, proposal: self.proposal($0)) }
    }

    func explicitAlignment(of guide: HorizontalAlignment, in bounds: CGRect, proposal: ProposedViewSize,
                           subviews: Subviews, cache: inout ()) -> CGFloat? {
        nil
    }
}
