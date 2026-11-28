import SwiftUI

public enum AIEBadgeVariant: CaseIterable, Sendable {
    case secondary, outline
}

/// Short status or category label. Radius full, text xs medium.
///
///     AIEBadge("Beta", variant: .outline, icon: .circleCheck)
public struct AIEBadge: View {
    private let text: String
    private let variant: AIEBadgeVariant
    private let icon: AIEIconName?

    @AIEColors private var colors

    public init(_ text: String, variant: AIEBadgeVariant = .secondary, icon: AIEIconName? = nil) {
        self.text = text
        self.variant = variant
        self.icon = icon
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: AIERadius.full)
        HStack(spacing: AIESpace.s1) {
            if let icon { AIEIcon(icon) }
            Text(text)
        }
        .aieText(.xs, weight: .medium)
        .lineLimit(1)
        .fixedSize()
        .foregroundStyle(foreground)
        .padding(.horizontal, AIESpace.s2)
        .padding(.vertical, AIESpace.s1)
        .background(background, in: shape)
        .overlay {
            if variant == .outline {
                shape.strokeBorder(colors.border, lineWidth: 1)
            }
        }
    }

    private var foreground: Color {
        switch variant {
        case .secondary: colors.secondaryForeground
        case .outline: colors.foreground
        }
    }

    private var background: Color {
        switch variant {
        case .secondary: colors.secondary
        case .outline: .clear
        }
    }
}
