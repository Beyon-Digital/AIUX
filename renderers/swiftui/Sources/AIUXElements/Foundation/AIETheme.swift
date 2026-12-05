import SwiftUI

/// Light and dark palettes. Apps re-theme with `.aieTheme(_:)`.
public struct AIEThemeValues: Sendable {
    public var light: AIEPalette
    public var dark: AIEPalette
    public var fonts: AIEFonts

    public init(light: AIEPalette = .light, dark: AIEPalette = .dark, fonts: AIEFonts = AIEFonts()) {
        self.light = light
        self.dark = dark
        self.fonts = fonts
    }
}

private struct AIEThemeKey: EnvironmentKey {
    static let defaultValue = AIEThemeValues()
}

public extension EnvironmentValues {
    var aieTheme: AIEThemeValues {
        get { self[AIEThemeKey.self] }
        set { self[AIEThemeKey.self] = newValue }
    }
}

public extension View {
    func aieTheme(_ theme: AIEThemeValues) -> some View {
        environment(\.aieTheme, theme)
    }
}

/// The palette for the current appearance: `@AIEColors private var colors`.
@propertyWrapper
public struct AIEColors: DynamicProperty {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.aieTheme) private var theme

    public init() {}

    public var wrappedValue: AIEPalette { scheme == .dark ? theme.dark : theme.light }
}
