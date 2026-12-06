import SwiftUI

public enum AIEButtonVariant: CaseIterable, Sendable {
    case primary, outline, secondary, ghost, destructive, link
}

public enum AIEButtonSize: CaseIterable, Sendable {
    case regular, sm, xs, icon, iconSm, iconXs

    var height: CGFloat {
        switch self {
        case .regular, .icon: AIESize.control
        case .sm, .iconSm: AIESize.controlSm
        case .xs, .iconXs: AIESize.controlXs
        }
    }

    var isIcon: Bool { self == .icon || self == .iconSm || self == .iconXs }

    var horizontalPadding: CGFloat {
        switch self {
        case .regular: AIESpace.s4
        case .sm: AIESpace.s3
        case .xs: AIESpace.s2
        case .icon, .iconSm, .iconXs: 0
        }
    }

    var spacing: CGFloat { self == .regular ? AIESpace.s2 : AIESpace.s1 }

    var textStyle: AIETextStyle { self == .xs || self == .iconXs ? .xs : .sm }
}

/// `Button("Approve") { }.buttonStyle(.aie(.primary, size: .sm))`
/// Icon-only buttons need `.accessibilityLabel`.
public struct AIEButtonStyle: ButtonStyle {
    private let variant: AIEButtonVariant
    private let size: AIEButtonSize

    public init(_ variant: AIEButtonVariant = .primary, size: AIEButtonSize = .regular) {
        self.variant = variant
        self.size = size
    }

    public func makeBody(configuration: Configuration) -> some View {
        AIEButtonBody(configuration: configuration, variant: variant, size: size)
    }
}

public extension ButtonStyle where Self == AIEButtonStyle {
    static func aie(_ variant: AIEButtonVariant = .primary, size: AIEButtonSize = .regular) -> AIEButtonStyle {
        AIEButtonStyle(variant, size: size)
    }
}

private struct AIEButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let variant: AIEButtonVariant
    let size: AIEButtonSize

    @AIEColors private var colors
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.aieIsClosing) private var isClosing
    @Environment(\.aieFloatsOverContent) private var floats
    @Environment(\.aieRoundIconDiameter) private var roundIconDiameter
    @State private var isHovered = false

    private var isActive: Bool { isEnabled && (configuration.isPressed || isHovered) }

    private var foreground: Color {
        switch variant {
        case .primary: colors.primaryForeground
        case .outline, .ghost: colors.foreground
        case .secondary: colors.secondaryForeground
        case .destructive: colors.destructive
        case .link: colors.primary
        }
    }

    private var background: Color {
        switch variant {
        case .primary: colors.primary.opacity(isActive ? 0.8 : 1)
        case .secondary: colors.secondary.opacity(isActive ? 0.8 : 1)
        case .destructive: colors.destructive.opacity(isActive ? 0.2 : 0.1)
        case .outline:
            if scheme == .dark { colors.input.opacity(isActive ? 0.5 : 0.3) }
            else { isActive ? colors.muted : colors.background }
        case .ghost: isActive ? colors.muted : .clear
        case .link: .clear
        }
    }

    var body: some View {
        let round = size.isIcon ? roundIconDiameter : nil
        let height = round ?? size.height
        let shape = RoundedRectangle(
            cornerRadius: round.map { $0 / 2 } ?? AIERadius.md,
            style: round == nil ? .continuous : .circular)
        HStack(spacing: size.spacing) { configuration.label }
            .aieText(size.textStyle, weight: .medium)
            .lineLimit(1)
            .underline(variant == .link && isActive)
            .foregroundStyle(foreground)
            .padding(.horizontal, size.horizontalPadding)
            .frame(minWidth: size.isIcon ? height : nil, minHeight: height)
            .background(background, in: shape)
            // Outline fills can be translucent; text passing behind must not show.
            .background(floats && variant == .outline ? colors.background : .clear, in: shape)
            .overlay {
                if variant == .outline {
                    shape.strokeBorder(scheme == .dark ? colors.input : colors.border, lineWidth: 1)
                }
            }
            // Pressed feedback that is visible on every variant.
            .opacity(configuration.isPressed ? 0.8 : 1)
            .aieFocusRing()
            .opacity(isEnabled || isClosing ? 1 : 0.5)
            .aieHitTarget()
            .onHover { isHovered = $0 }
    }
}

private struct AIERoundIconDiameterKey: EnvironmentKey {
    static let defaultValue: CGFloat? = nil
}

extension EnvironmentValues {
    /// When set, icon buttons are circles of this diameter, as in a glass
    /// composer. The touch target stays 44 pt.
    var aieRoundIconDiameter: CGFloat? {
        get { self[AIERoundIconDiameterKey.self] }
        set { self[AIERoundIconDiameterKey.self] = newValue }
    }
}

private struct AIEFloatsOverContentKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// True for controls that scrolling content passes underneath.
    var aieFloatsOverContent: Bool {
        get { self[AIEFloatsOverContentKey.self] }
        set { self[AIEFloatsOverContentKey.self] = newValue }
    }
}

extension View {
    /// At least 44 x 44 pt on touch platforms. macOS keeps the visual size.
    func aieHitTarget() -> some View {
        #if os(macOS)
        contentShape(Rectangle())
        #else
        frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
        #endif
    }

    /// A 2 pt ring drawn while the enclosing control has focus.
    func aieFocusRing() -> some View {
        modifier(AIEFocusRing())
    }
}

private struct AIEFocusRing: ViewModifier {
    @Environment(\.isFocused) private var isFocused
    @AIEColors private var colors

    func body(content: Content) -> some View {
        content.overlay {
            if isFocused {
                RoundedRectangle(cornerRadius: AIERadius.lg)
                    .stroke(colors.ring, lineWidth: 2)
                    .padding(-2)
                    .allowsHitTesting(false)
            }
        }
    }
}
