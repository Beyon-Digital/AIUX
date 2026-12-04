import SwiftUI

/// Type scale from the design tokens. Scales with Dynamic Type.
public enum AIETextStyle: Sendable {
    case xs, sm, base, lg, xl, xl2

    var size: CGFloat {
        switch self {
        case .xs: 12
        case .sm: 14
        case .base: 16
        case .lg: 18
        case .xl: 20
        case .xl2: 24
        }
    }

    var lineHeight: CGFloat {
        switch self {
        case .xs: 16
        case .sm: 20
        case .base: 24
        case .lg, .xl: 28
        case .xl2: 32
        }
    }

    var relativeTo: Font.TextStyle {
        switch self {
        case .xs: .caption
        case .sm: .subheadline
        case .base: .body
        case .lg: .headline
        case .xl: .title3
        case .xl2: .title2
        }
    }
}

private struct AIETextModifier: ViewModifier {
    @ScaledMetric private var size: CGFloat
    private let style: AIETextStyle
    private let weight: Font.Weight
    private let monospaced: Bool
    @Environment(\.aieTheme) private var theme

    init(style: AIETextStyle, weight: Font.Weight, monospaced: Bool) {
        _size = ScaledMetric(wrappedValue: style.size, relativeTo: style.relativeTo)
        self.style = style
        self.weight = weight
        self.monospaced = monospaced
    }

    func body(content: Content) -> some View {
        content
            .font(theme.fonts.font(style, size: size, weight: weight, monospaced: monospaced))
            .lineSpacing(max(0, (style.lineHeight - style.size * 1.2) * size / style.size))
    }
}

public extension View {
    /// `Text("Hi").aieText(.sm, weight: .medium)`
    func aieText(_ style: AIETextStyle, weight: Font.Weight = .regular, monospaced: Bool = false) -> some View {
        modifier(AIETextModifier(style: style, weight: weight, monospaced: monospaced))
    }
}
