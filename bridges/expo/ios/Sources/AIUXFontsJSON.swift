import Foundation
import UIKit
#if canImport(AIUXElements)
import AIUXElements
#endif

/// `AIUXThemeInput.fonts` → element fonts. A name may be a face's PostScript
/// name or a registered family alias, as `expo-font` registers it.
enum AIUXFontsJSON {
    static func parse(_ value: Any?) -> AIEFonts {
        guard let fonts = value as? [String: Any] else { return AIEFonts() }
        return AIEFonts(
            sans: family(fonts["sans"]),
            heading: family(fonts["heading"]),
            mono: family(fonts["mono"])
        )
    }

    private static func family(_ value: Any?) -> AIEFontFamily? {
        if let name = value as? String { return face(name).map { AIEFontFamily($0) } }
        guard let files = value as? [String: Any],
              let regular = (files["regular"] as? String).flatMap(face)
        else { return nil }
        return AIEFontFamily(
            regular,
            medium: (files["medium"] as? String).flatMap(face),
            semibold: (files["semibold"] as? String).flatMap(face),
            bold: (files["bold"] as? String).flatMap(face)
        )
    }

    /// `nil` for a name nothing registered, so the system font is used.
    private static func face(_ name: String) -> String? {
        if UIFont(name: name, size: 12) != nil { return name }
        return UIFont.fontNames(forFamilyName: name).first
    }
}
