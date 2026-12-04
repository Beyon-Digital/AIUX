import SwiftUI
import UIKit
#if canImport(AIUXElements)
import AIUXElements
#endif

/// `AIUXThemeInput` JSON → element palettes. Element views apply `colors` and
/// `colorScheme`; roles missing from the payload keep the generated tokens.
struct AIUXElementTheme {
    var values = AIEThemeValues()
    var style: UIUserInterfaceStyle = .unspecified

    /// The scheme the host forced, or `nil` when the system decides.
    var forcedScheme: ColorScheme? {
        switch style {
        case .light: .light
        case .dark: .dark
        default: nil
        }
    }

    init(json: String?) {
        guard let json,
              let root = try? JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any]
        else { return }

        switch root["colorScheme"] as? String {
        case "light": style = .light
        case "dark": style = .dark
        default: break
        }

        // Sheets and popovers take their colour scheme from the window, not from
        // this view, so a forced scheme uses one palette for both.
        defer {
            switch style {
            case .light: values.dark = values.light
            case .dark: values.light = values.dark
            default: break
            }
        }

        values.fonts = AIUXFontsJSON.parse(root["fonts"])

        guard let colors = root["colors"] as? [String: Any] else { return }
        let scoped = colors["light"] is [String: Any] || colors["dark"] is [String: Any]
        Self.apply(scoped ? colors["light"] : colors, to: &values.light)
        Self.apply(scoped ? colors["dark"] : colors, to: &values.dark)
    }

    /// Same mapping as the web and Android element views: AIUX `accent` is the
    /// element `primary`, and the element `accent` is the hover fill.
    private static func apply(_ source: Any?, to palette: inout AIEPalette) {
        guard let roles = source as? [String: Any] else { return }
        func color(_ role: String) -> Color? {
            (roles[role] as? String).flatMap(AIUXThemeJSON.parseColor)
        }
        func set(_ role: String, _ paths: WritableKeyPath<AIEPalette, Color>...) {
            guard let value = color(role) else { return }
            for path in paths { palette[keyPath: path] = value }
        }

        set("background", \.background)
        set(
            "foreground",
            \.foreground, \.cardForeground, \.popoverForeground,
            \.secondaryForeground, \.accentForeground
        )
        set("surface", \.secondary, \.muted, \.accent)
        set("surfaceElevated", \.card, \.popover)
        set("accent", \.primary, \.ring)
        set("accentForeground", \.primaryForeground)
        set("muted", \.mutedForeground)
        set("mutedForeground", \.mutedForeground)
        set("destructive", \.destructive)
        set("success", \.success)
        set("warning", \.warning)
        set("border", \.border, \.input)
    }
}
