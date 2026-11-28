import SwiftUI

public enum AIEBubbleVariant: CaseIterable, Sendable {
    case `default`, secondary, muted, tinted, outline, ghost, destructive
}

/// Message bubble. Caps its width at 80% of the container, except `.ghost`,
/// which is full width with no padding. Reactions overlap the top or bottom edge.
///
///     AIEBubble(variant: .muted, align: .end, reactions: ["👍 2"]) {
///         Text("Can you check the totals?")
///     }
public struct AIEBubble<Content: View>: View {
    private let variant: AIEBubbleVariant
    private let align: AIEAlign
    private let reactions: [String]
    private let reactionsAtTop: Bool
    private let content: Content

    @AIEColors private var colors

    public init(
        variant: AIEBubbleVariant = .default,
        align: AIEAlign = .start,
        reactions: [String] = [],
        reactionsAtTop: Bool = false,
        @ViewBuilder content: () -> Content
    ) {
        self.variant = variant
        self.align = align
        self.reactions = reactions
        self.reactionsAtTop = reactionsAtTop
        self.content = content()
    }

    public var body: some View {
        let style = palette
        let isGhost = variant == .ghost
        let shape = RoundedRectangle(cornerRadius: AIERadius.xl)
        let bubble = content
            .aieText(.sm)
            .foregroundStyle(style.foreground)
            .padding(.horizontal, isGhost ? 0 : AIESpace.s3)
            .padding(.vertical, isGhost ? 0 : AIESpace.s2)
            .background(style.fill, in: shape)
            .overlay {
                if let stroke = style.stroke {
                    shape.strokeBorder(stroke, lineWidth: 1)
                }
            }
            .overlay(alignment: reactionAlignment) {
                if !reactions.isEmpty {
                    reactionRow
                        .offset(y: reactionsAtTop ? -AIESpace.s2 : AIESpace.s2)
                }
            }
        let layout = AIEFractionWidthLayout(fraction: AIESize.bubbleMaxFraction, trailing: align == .end)

        if isGhost {
            bubble.frame(maxWidth: .infinity, alignment: align == .end ? .trailing : .leading)
        } else {
            layout { bubble }
        }
    }

    private struct Palette {
        var fill: Color
        var foreground: Color
        var stroke: Color?
    }

    private var palette: Palette {
        switch variant {
        case .default: Palette(fill: colors.primary, foreground: colors.primaryForeground, stroke: nil)
        case .secondary: Palette(fill: colors.secondary, foreground: colors.secondaryForeground, stroke: nil)
        case .muted: Palette(fill: colors.muted, foreground: colors.foreground, stroke: nil)
        case .tinted: Palette(fill: colors.primary.opacity(0.1), foreground: colors.foreground, stroke: nil)
        case .outline: Palette(fill: .clear, foreground: colors.foreground, stroke: colors.border)
        case .ghost: Palette(fill: .clear, foreground: colors.foreground, stroke: nil)
        case .destructive: Palette(fill: colors.destructive.opacity(0.1), foreground: colors.destructive, stroke: nil)
        }
    }

    private var reactionAlignment: Alignment {
        Alignment(
            horizontal: align == .end ? .trailing : .leading,
            vertical: reactionsAtTop ? .top : .bottom
        )
    }

    private var reactionRow: some View {
        HStack(spacing: AIESpace.s1) {
            ForEach(Array(reactions.enumerated()), id: \.offset) { _, reaction in
                Text(reaction)
                    .aieText(.xs)
                    .foregroundStyle(colors.mutedForeground)
                    .padding(.horizontal, AIESpace.s2)
                    .padding(.vertical, AIESpace.s1)
                    .background(colors.background, in: Capsule())
                    .overlay {
                        Capsule().strokeBorder(colors.border, lineWidth: 1)
                    }
            }
        }
        .padding(.horizontal, AIESpace.s3)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Reactions: " + reactions.joined(separator: ", "))
    }
}

/// Lets the child hug its content, up to a fraction of the proposed width.
struct AIEFractionWidthLayout: Layout {
    var fraction: CGFloat
    var trailing: Bool

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let subview = subviews.first else { return .zero }
        let maxWidth = proposal.width.map { $0 * fraction }
        return subview.sizeThatFits(ProposedViewSize(width: maxWidth, height: nil))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let subview = subviews.first else { return }
        // bounds already honours the fraction (see sizeThatFits); applying it again wraps short bubbles.
        let size = subview.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
        let x = trailing ? bounds.maxX - size.width : bounds.minX
        subview.place(
            at: CGPoint(x: x, y: bounds.minY),
            anchor: .topLeading,
            proposal: ProposedViewSize(size)
        )
    }
}
