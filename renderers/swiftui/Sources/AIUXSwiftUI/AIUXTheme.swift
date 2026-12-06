import SwiftUI
#if canImport(AIUXElements)
import AIUXElements
#endif

// MARK: - Theme contract (plan §7)
//
// Theme is platform-neutral: hosts supply semantic *roles*, never literal
// component styling. `AIUXTheme` carries the full role contract — colors,
// typography, spacing, radius, motion, density — with separate light and
// dark palettes so both appearances work from day one.

/// A color that adapts to light/dark appearance.
public struct AIUXColor {
    public var light: Color
    public var dark: Color

    public init(light: Color, dark: Color) {
        self.light = light
        self.dark = dark
    }

    /// One color for both appearances.
    public init(_ color: Color) {
        self.init(light: color, dark: color)
    }

    /// Build from 8-bit sRGB channels per appearance.
    public init(
        light: (r: Double, g: Double, b: Double, a: Double),
        dark: (r: Double, g: Double, b: Double, a: Double)
    ) {
        self.init(
            light: Color(.sRGB, red: light.r, green: light.g, blue: light.b, opacity: light.a),
            dark: Color(.sRGB, red: dark.r, green: dark.g, blue: dark.b, opacity: dark.a)
        )
    }

    public func resolve(in scheme: ColorScheme) -> Color {
        scheme == .dark ? dark : light
    }
}

/// The §7 color roles, mapped onto SwiftUI `Color`s per appearance.
public struct AIUXColorRoles {
    public var background: AIUXColor
    public var surface: AIUXColor
    public var surfaceElevated: AIUXColor
    public var userSurface: AIUXColor
    public var assistantSurface: AIUXColor
    public var accent: AIUXColor
    public var accentForeground: AIUXColor
    public var muted: AIUXColor
    public var border: AIUXColor
    public var destructive: AIUXColor
    public var success: AIUXColor
    public var warning: AIUXColor
    /// Composer/input surface — darker than elevated cards in dark mode.
    public var inputSurface: AIUXColor
    /// Code block chrome — dark in both appearances like ChatGPT.
    public var codeSurface: AIUXColor
    public var codeForeground: AIUXColor

    /// Secondary text/icon tone derived from `muted` by default.
    public func foreground(in scheme: ColorScheme) -> Color {
        muted.resolve(in: scheme)
    }
}

/// The §7 typography roles, mapped onto SwiftUI `Font`s. All defaults use
/// dynamic text styles so Dynamic Type scaling works unchanged.
public struct AIUXTypography {
    public var body: Font
    public var caption: Font
    public var label: Font
    public var heading: Font
    public var title: Font
    public var code: Font

    /// These roles in the host's families, still scaling with Dynamic Type.
    func using(_ fonts: AIEFonts) -> AIUXTypography {
        func custom(_ family: AIEFontFamily?, _ size: CGFloat, _ style: Font.TextStyle,
                    _ weight: Font.Weight, or fallback: Font) -> Font {
            guard let family else { return fallback }
            let name = weight == .semibold ? family.semibold : weight == .medium ? family.medium : family.regular
            let font = Font.custom(name ?? family.regular, size: size, relativeTo: style)
            return name == nil ? font.weight(weight) : font
        }
        let heading = fonts.heading ?? fonts.sans
        return AIUXTypography(
            body: custom(fonts.sans, 17, .body, .regular, or: body),
            caption: custom(fonts.sans, 12, .caption, .regular, or: caption),
            label: custom(fonts.sans, 16, .callout, .medium, or: label),
            heading: custom(heading, 17, .headline, .semibold, or: self.heading),
            title: custom(heading, 20, .title3, .semibold, or: title),
            code: custom(fonts.mono, 16, .callout, .regular, or: code)
        )
    }
}

/// The §7 spacing scale. Semantic tokens only — host supplies point values.
public struct AIUXSpacing: Equatable, Sendable {
    public var xs: CGFloat
    public var sm: CGFloat
    public var md: CGFloat
    public var lg: CGFloat
    public var xl: CGFloat

    public func gap(_ token: AIUXGap) -> CGFloat {
        switch token {
        case .xs: return xs
        case .sm: return sm
        case .md: return md
        case .lg: return lg
        case .xl: return xl
        }
    }

    public func padding(_ token: AIUXPadding) -> CGFloat {
        switch token {
        case .none: return 0
        case .xs: return xs
        case .sm: return sm
        case .md: return md
        case .lg: return lg
        }
    }
}

/// The §7 radius scale. `full` yields capsule geometry.
public struct AIUXRadiusTokens: Equatable, Sendable {
    public var sm: CGFloat
    public var md: CGFloat
    public var lg: CGFloat
    /// Applied to `Capsule`-style elements; a large finite value so it also
    /// works as a `RoundedRectangle` radius.
    public var full: CGFloat

    public func radius(_ token: AIUXRadius?) -> CGFloat {
        switch token {
        case .none: return 0
        case .sm: return sm
        case .md: return md
        case .lg: return lg
        case .full: return full
        }
    }
}

/// The §7 motion contract. All animations key off `duration` and must be
/// gated by `accessibilityReduceMotion` at the call site.
public struct AIUXMotion {
    /// Base transition duration in seconds.
    public var duration: Double

    /// The standard AIUX transition (streaming deltas, surface updates).
    public var standard: Animation {
        .easeOut(duration: duration)
    }

    /// A motion-respecting variant of `animation(_:value:)`.
    public func animation<V: Equatable>(reduced: Bool, value: V) -> Animation? {
        reduced ? nil : standard
    }
}

/// The §7 density scale — multiplies the spacing scale.
public enum AIUXDensity: String, Equatable, Sendable {
    case compact, regular, spacious

    public var factor: CGFloat {
        switch self {
        case .compact: return 0.8
        case .regular: return 1.0
        case .spacious: return 1.25
        }
    }
}

/// How surface cards and their buttons are drawn.
public enum AIUXSurfaceStyle: String, Sendable {
    /// A bordered card with the theme's radii.
    case bordered
    /// A card in the shape and material of the glass composer, with the
    /// system's capsule buttons stacked at full width. Without Liquid Glass the
    /// card is solid and keeps that shape.
    case glass
}

/// The complete AIUX theme. Views read it via `@Environment(\.aiuxTheme)` and
/// resolve colors against `@Environment(\.colorScheme)`.
public struct AIUXTheme {
    public var colors: AIUXColorRoles
    public var typography: AIUXTypography
    public var spacing: AIUXSpacing
    public var radius: AIUXRadiusTokens
    public var motion: AIUXMotion
    public var density: AIUXDensity
    /// Custom fonts, for the elements and for the typography roles above.
    public var fonts = AIEFonts() {
        didSet { typography = typography.using(fonts) }
    }
    /// How surfaces are drawn.
    public var surfaceStyle = AIUXSurfaceStyle.bordered

    /// The corner radius of a surface card.
    public var surfaceRadius: CGFloat {
        surfaceStyle == .glass ? AIEGlass.radius : radius.radius(.lg)
    }

    /// Whether a surface's actions sit one above the other at full width.
    public var stacksSurfaceActions: Bool { surfaceStyle == .glass }

    /// The palette for a given appearance.
    public func colors(for scheme: ColorScheme) -> AIUXResolvedColors {
        AIUXResolvedColors(roles: colors, scheme: scheme)
    }

    /// Density-scaled spacing lookup.
    public func space(_ token: AIUXGap) -> CGFloat {
        spacing.gap(token) * density.factor
    }

    /// Density-scaled padding lookup.
    public func padding(_ token: AIUXPadding?) -> CGFloat {
        spacing.padding(token ?? .none) * density.factor
    }
}

/// The color roles already resolved for one appearance — what views consume.
public struct AIUXResolvedColors {
    public var background: Color
    public var surface: Color
    public var surfaceElevated: Color
    public var userSurface: Color
    public var assistantSurface: Color
    public var accent: Color
    public var accentForeground: Color
    public var muted: Color
    public var border: Color
    public var destructive: Color
    public var success: Color
    public var warning: Color
    public var inputSurface: Color
    public var codeSurface: Color
    public var codeForeground: Color

    init(roles: AIUXColorRoles, scheme: ColorScheme) {
        background = roles.background.resolve(in: scheme)
        surface = roles.surface.resolve(in: scheme)
        surfaceElevated = roles.surfaceElevated.resolve(in: scheme)
        userSurface = roles.userSurface.resolve(in: scheme)
        assistantSurface = roles.assistantSurface.resolve(in: scheme)
        accent = roles.accent.resolve(in: scheme)
        accentForeground = roles.accentForeground.resolve(in: scheme)
        muted = roles.muted.resolve(in: scheme)
        border = roles.border.resolve(in: scheme)
        destructive = roles.destructive.resolve(in: scheme)
        success = roles.success.resolve(in: scheme)
        warning = roles.warning.resolve(in: scheme)
        inputSurface = roles.inputSurface.resolve(in: scheme)
        codeSurface = roles.codeSurface.resolve(in: scheme)
        codeForeground = roles.codeForeground.resolve(in: scheme)
    }
}

// MARK: - Defaults

extension AIUXTheme {
    /// The stock AIUX theme: the generated element tokens as color roles,
    /// platform text styles. Hosts replace roles wholesale; they never restyle
    /// parts.
    public static let `default` = AIUXTheme(
        colors: AIUXColorRoles(
            background: token(\.background),
            surface: token(\.secondary),
            surfaceElevated: token(\.card),
            userSurface: token(\.muted),
            assistantSurface: AIUXColor(.clear),
            accent: token(\.primary),
            accentForeground: token(\.primaryForeground),
            muted: token(\.mutedForeground),
            border: token(\.border),
            destructive: token(\.destructive),
            success: token(\.success),
            warning: token(\.warning),
            inputSurface: token(\.background),
            codeSurface: token(\.muted),
            codeForeground: token(\.foreground)
        ),
        typography: AIUXTypography(
            body: .body,
            caption: .caption,
            label: .callout.weight(.medium),
            heading: .headline,
            title: .title3.weight(.semibold),
            code: .callout.monospaced()
        ),
        spacing: AIUXSpacing(xs: 4, sm: 8, md: 12, lg: 16, xl: 24),
        radius: AIUXRadiusTokens(sm: 6, md: 10, lg: 16, full: 999),
        motion: AIUXMotion(duration: 0.18),
        density: .regular
    )
}

// MARK: - Element palette

extension AIUXTheme {
    private static func token(_ role: KeyPath<AIEPalette, Color>) -> AIUXColor {
        AIUXColor(light: AIEPalette.light[keyPath: role], dark: AIEPalette.dark[keyPath: role])
    }

    /// The color roles as the element palettes. Roles the theme lacks (such as
    /// the foreground and syntax colors) keep their tokens. `assistantSurface`,
    /// `codeSurface` and `codeForeground` have no element counterpart.
    public var elementTheme: AIEThemeValues {
        AIEThemeValues(
            light: elementPalette(base: .light, scheme: .light),
            dark: elementPalette(base: .dark, scheme: .dark),
            fonts: fonts
        )
    }

    /// The element theme with `inputSurface` behind the composer.
    var composerElementTheme: AIEThemeValues {
        var theme = elementTheme
        theme.light.background = colors.inputSurface.light
        theme.dark.background = colors.inputSurface.dark
        return theme
    }

    private func elementPalette(base: AIEPalette, scheme: ColorScheme) -> AIEPalette {
        let roles = AIUXResolvedColors(roles: colors, scheme: scheme)
        var palette = base
        palette.background = roles.background
        palette.card = roles.surfaceElevated
        palette.popover = roles.surfaceElevated
        palette.primary = roles.accent
        palette.primaryForeground = roles.accentForeground
        palette.secondary = roles.surface
        palette.accent = roles.surface
        palette.muted = roles.userSurface
        palette.mutedForeground = roles.muted
        palette.destructive = roles.destructive
        palette.success = roles.success
        palette.warning = roles.warning
        palette.border = roles.border
        // The tokens draw inputs and the focus ring in their own tones; they
        // follow the theme only once the host changes the source role.
        if roles.border != base.border { palette.input = roles.border }
        if roles.accent != base.primary { palette.ring = roles.accent }
        return palette
    }
}

// MARK: - Environment

private struct AIUXThemeKey: EnvironmentKey {
    static let defaultValue: AIUXTheme = .default
}

extension EnvironmentValues {
    /// The active AIUX theme; set with `.aiuxTheme(_:)`.
    public var aiuxTheme: AIUXTheme {
        get { self[AIUXThemeKey.self] }
        set { self[AIUXThemeKey.self] = newValue }
    }
}

extension View {
    /// Apply an AIUX theme to a subtree, elements included.
    public func aiuxTheme(_ theme: AIUXTheme) -> some View {
        environment(\.aiuxTheme, theme)
            .aieTheme(theme.elementTheme)
    }
}
