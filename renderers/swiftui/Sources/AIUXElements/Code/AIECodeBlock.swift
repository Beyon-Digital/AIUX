import SwiftUI

public enum AIECodeBlockSize: CaseIterable, Hashable, Sendable {
    case regular, sm

    var textStyle: AIETextStyle { self == .regular ? .sm : .xs }
}

/// A bordered, syntax-highlighted code block.
///
/// `addedLines`, `removedLines` and `highlightedLines` use the numbers shown in
/// the gutter (the first line is `startLine`). With `maxHeight` the block
/// scrolls vertically; apply `.defaultScrollAnchor(.bottomLeading)` to follow
/// the end of growing output.
public struct AIECodeBlock<Actions: View>: View {
    private let code: String
    private let language: String?
    private let title: String?
    private let lineNumbers: Bool
    private let startLine: Int
    private let wrap: Bool
    private let size: AIECodeBlockSize
    private let destructive: Bool
    private let addedLines: Set<Int>
    private let removedLines: Set<Int>
    private let highlightedLines: Set<Int>
    private let maxHeight: CGFloat?
    private let showCopy: Bool
    private let actions: Actions

    @Environment(\.aieTheme) private var theme
    @AIEColors private var colors
    @ScaledMetric private var fontScale: CGFloat = 1
    @State private var contentHeight: CGFloat?
    @State private var viewportWidth: CGFloat = 0

    public init(
        code: String,
        language: String? = nil,
        title: String? = nil,
        lineNumbers: Bool = false,
        startLine: Int = 1,
        wrap: Bool = false,
        size: AIECodeBlockSize = .regular,
        destructive: Bool = false,
        addedLines: Set<Int> = [],
        removedLines: Set<Int> = [],
        highlightedLines: Set<Int> = [],
        maxHeight: CGFloat? = nil,
        showCopy: Bool = true,
        @ViewBuilder actions: () -> Actions
    ) {
        self.code = code
        self.language = language
        self.title = title
        self.lineNumbers = lineNumbers
        self.startLine = startLine
        self.wrap = wrap
        self.size = size
        self.destructive = destructive
        self.addedLines = addedLines
        self.removedLines = removedLines
        self.highlightedLines = highlightedLines
        self.maxHeight = maxHeight
        self.showCopy = showCopy
        self.actions = actions()
    }

    public var body: some View {
        var lines = AIEHighlightCache.shared.lines(code, language: language)
        if lines.count > 1, lines.last?.isEmpty == true { lines.removeLast() }
        let hasHeader = title != nil || Actions.self != EmptyView.self
        let shape = RoundedRectangle(cornerRadius: AIERadius.lg)

        return VStack(alignment: .leading, spacing: 0) {
            if hasHeader {
                header(lines)
                Rectangle().fill(borderColor).frame(height: 1)
            }
            HStack(alignment: .top, spacing: 0) {
                scrollingCode(lines)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    // Code reads left to right in every locale.
                    .environment(\.layoutDirection, .leftToRight)
                if !hasHeader, showCopy {
                    copyButton(lines).padding(AIESpace.s1)
                }
            }
        }
        .background(destructive ? colors.destructive.opacity(0.1) : colors.card)
        .clipShape(shape)
        .overlay(shape.strokeBorder(borderColor, lineWidth: 1))
    }

    private var borderColor: Color {
        destructive ? colors.destructive : colors.border
    }

    private var baseColor: Color {
        destructive ? colors.destructive : colors.foreground
    }

    private func header(_ lines: [[AIEToken]]) -> some View {
        HStack(spacing: AIESpace.s2) {
            if let title {
                Text(title)
                    .aieText(.xs, weight: .medium)
                    .foregroundStyle(destructive ? colors.destructive : colors.mutedForeground)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .accessibilityAddTraits(.isHeader)
            }
            Spacer(minLength: 0)
            actions
            if showCopy { copyButton(lines) }
        }
        .padding(.leading, AIESpace.s3)
        .padding(.trailing, AIESpace.s1)
        .padding(.vertical, AIESpace.s1)
        .frame(minHeight: AIESize.control)
    }

    private func copyButton(_ lines: [[AIEToken]]) -> some View {
        // Escape sequences are never put on the clipboard.
        let text = AIELanguage.normalize(language) == "ansi"
            ? lines.map { $0.map(\.text).joined() }.joined(separator: "\n")
            : code
        return AIECodeCopyButton(text: text)
    }

    @ViewBuilder
    private func scrollingCode(_ lines: [[AIEToken]]) -> some View {
        if let maxHeight {
            ScrollView(.vertical) {
                horizontalCode(lines)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
            }
            .frame(height: contentHeight.map { min($0, maxHeight) })
            .frame(maxHeight: maxHeight)
        } else {
            horizontalCode(lines)
        }
    }

    @ViewBuilder
    private func horizontalCode(_ lines: [[AIEToken]]) -> some View {
        if wrap {
            codeBody(lines)
        } else {
            ScrollView(.horizontal) {
                codeBody(lines)
            }
            .defaultScrollAnchor(.topLeading)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { viewportWidth = $0 }
        }
    }

    private var marksLines: Bool { !addedLines.isEmpty || !removedLines.isEmpty }

    @ViewBuilder
    private func codeBody(_ lines: [[AIEToken]]) -> some View {
        if !lineNumbers, !marksLines, highlightedLines.isEmpty {
            // One Text, so a selection can span lines.
            Text(joined(lines))
                .aieText(size.textStyle, monospaced: true)
                .textSelection(.enabled)
                .fixedSize(horizontal: !wrap, vertical: true)
                .padding(AIESpace.s3)
                .frame(maxWidth: wrap ? .infinity : nil, alignment: .leading)
        } else {
            // The hidden widest number keeps every gutter the same width.
            let last = startLine + lines.count - 1
            let digits = max(String(startLine).count, String(last).count)
            let gutter = String(repeating: "0", count: digits)
            AIEStretchColumn(minWidth: wrap ? 0 : viewportWidth) {
                ForEach(lines.indices, id: \.self) { index in
                    row(lines[index], number: startLine + index, gutter: gutter)
                }
            }
            .padding(.vertical, AIESpace.s2)
        }
    }

    private func row(_ tokens: [AIEToken], number: Int, gutter: String) -> some View {
        let added = addedLines.contains(number)
        let removed = !added && removedLines.contains(number)
        let highlighted = highlightedLines.contains(number)
        let tint: Color = added ? colors.success.opacity(0.1)
            : removed ? colors.destructive.opacity(0.1)
            : highlighted ? colors.muted : .clear
        let plain = tokens.map(\.text).joined()
        let state = added ? "Added: " : removed ? "Removed: " : highlighted ? "Highlighted: " : ""

        return HStack(alignment: .firstTextBaseline, spacing: AIESpace.s2) {
            if lineNumbers {
                Text(verbatim: gutter)
                    .hidden()
                    .overlay(alignment: .trailing) { Text(verbatim: String(number)).fixedSize() }
                    .foregroundStyle(colors.mutedForeground)
                    .accessibilityHidden(true)
            }
            if marksLines {
                Text(verbatim: added ? "+" : removed ? "-" : " ")
                    .foregroundStyle(added ? colors.success : colors.destructive)
                    .accessibilityHidden(true)
            }
            Text(tokens.isEmpty ? AttributedString(" ") : attributed(tokens))
                .textSelection(.enabled)
                .fixedSize(horizontal: !wrap, vertical: true)
                .accessibilityLabel(Text(verbatim: state + (plain.isEmpty ? "Blank line" : plain)))
        }
        .aieText(size.textStyle, monospaced: true)
        .padding(.horizontal, AIESpace.s3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint)
        // A bar as well as a tint, so highlighting is not colour alone.
        .overlay(alignment: .leading) {
            if highlighted { Rectangle().fill(colors.ring).frame(width: 2) }
        }
    }

    private func joined(_ lines: [[AIEToken]]) -> AttributedString {
        var result = AttributedString()
        for (index, line) in lines.enumerated() {
            if index > 0 { result.append(AttributedString("\n")) }
            result.append(attributed(line))
        }
        return result
    }

    private func attributed(_ tokens: [AIEToken]) -> AttributedString {
        var result = AttributedString()
        for token in tokens {
            var run = AttributedString(token.text)
            run.foregroundColor = color(for: token)
            if token.bold {
                run.font = theme.fonts.font(
                    size.textStyle, size: size.textStyle.size * fontScale, weight: .semibold, monospaced: true)
            }
            result.append(run)
        }
        return result
    }

    private func color(for token: AIEToken) -> Color {
        if let ansi = token.ansi {
            return switch ansi {
            case .black, .white: baseColor
            case .red: colors.destructive
            case .green: colors.success
            case .yellow: colors.warning
            case .blue: colors.syntaxNumber
            case .magenta: colors.syntaxFunction
            case .cyan: colors.syntaxString
            case .gray: colors.mutedForeground
            }
        }
        return switch token.kind {
        case .keyword: colors.syntaxKeyword
        case .string: colors.syntaxString
        case .comment: colors.syntaxComment
        case .number: colors.syntaxNumber
        case .function: colors.syntaxFunction
        case .type: colors.syntaxType
        case .plain: baseColor
        }
    }
}

public extension AIECodeBlock where Actions == EmptyView {
    init(
        code: String,
        language: String? = nil,
        title: String? = nil,
        lineNumbers: Bool = false,
        startLine: Int = 1,
        wrap: Bool = false,
        size: AIECodeBlockSize = .regular,
        destructive: Bool = false,
        addedLines: Set<Int> = [],
        removedLines: Set<Int> = [],
        highlightedLines: Set<Int> = [],
        maxHeight: CGFloat? = nil,
        showCopy: Bool = true
    ) {
        self.init(
            code: code, language: language, title: title, lineNumbers: lineNumbers,
            startLine: startLine, wrap: wrap, size: size, destructive: destructive,
            addedLines: addedLines, removedLines: removedLines, highlightedLines: highlightedLines,
            maxHeight: maxHeight, showCopy: showCopy, actions: { EmptyView() }
        )
    }
}

/// Shows a check for two seconds after copying and announces it.
private struct AIECodeCopyButton: View {
    let text: String
    @State private var copies = 0
    @State private var copied = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button {
            AIEClipboard.copy(text)
            copied = true
            copies += 1
            AccessibilityNotification.Announcement("Copied").post()
        } label: {
            AIEIcon(copied ? .check : .copy)
                .contentTransition(.opacity)
                .animation(reduceMotion ? nil : .easeOut(duration: AIEMotion.fast), value: copied)
        }
        .buttonStyle(.aie(.ghost, size: .iconSm))
        .accessibilityLabel(copied ? "Copied" : "Copy code")
        .task(id: copies) {
            guard copied else { return }
            try? await Task.sleep(for: .seconds(2))
            if !Task.isCancelled { copied = false }
        }
    }
}

/// A leading-aligned column whose rows all take the width of the widest one (at
/// least `minWidth`), so line tints reach the edge inside a horizontal scroll.
private struct AIEStretchColumn: Layout {
    var minWidth: CGFloat

    private func width(_ proposal: ProposedViewSize, _ subviews: Subviews) -> CGFloat {
        if minWidth == 0, let proposed = proposal.width, proposed.isFinite { return proposed }
        return subviews.reduce(minWidth) { max($0, $1.sizeThatFits(.unspecified).width) }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = width(proposal, subviews)
        let height = subviews.reduce(0) {
            $0 + $1.sizeThatFits(ProposedViewSize(width: width, height: nil)).height
        }
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        let proposal = ProposedViewSize(width: bounds.width, height: nil)
        for subview in subviews {
            subview.place(at: CGPoint(x: bounds.minX, y: y), anchor: .topLeading, proposal: proposal)
            y += subview.sizeThatFits(proposal).height
        }
    }
}
