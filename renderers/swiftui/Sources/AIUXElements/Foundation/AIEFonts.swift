import SwiftUI

/// A font family the host has registered, by PostScript or family name.
/// `regular` is enough; list a file per weight where weights ship separately.
public struct AIEFontFamily: Equatable, Sendable {
    public var regular: String
    public var medium: String?
    public var semibold: String?
    public var bold: String?

    public init(_ regular: String, medium: String? = nil, semibold: String? = nil, bold: String? = nil) {
        self.regular = regular
        self.medium = medium
        self.semibold = semibold
        self.bold = bold
    }

    /// The face for a weight, and the weight still to synthesize on it.
    func face(for weight: Font.Weight) -> (name: String, synthesize: Font.Weight?) {
        let file: String? = switch weight {
        case .medium: medium
        case .semibold: semibold ?? bold
        case .bold, .heavy, .black: bold ?? semibold
        default: regular
        }
        if let file { return (file, nil) }
        return (regular, weight)
    }
}

/// Custom fonts for the elements. A missing family keeps the system font.
///
///     AIEThemeValues(fonts: AIEFonts(sans: AIEFontFamily("DMSans-Regular")))
public struct AIEFonts: Equatable, Sendable {
    /// Body text, labels and the composer.
    public var sans: AIEFontFamily?
    /// The two heading sizes; falls back to `sans`.
    public var heading: AIEFontFamily?
    /// Code and other fixed-width text.
    public var mono: AIEFontFamily?

    public init(sans: AIEFontFamily? = nil, heading: AIEFontFamily? = nil, mono: AIEFontFamily? = nil) {
        self.sans = sans
        self.heading = heading
        self.mono = mono
    }

    func family(for style: AIETextStyle, monospaced: Bool) -> AIEFontFamily? {
        if monospaced { return mono }
        if style == .xl || style == .xl2 { return heading ?? sans }
        return sans
    }

    /// The font for a style at an already scaled size.
    public func font(
        _ style: AIETextStyle,
        size: CGFloat,
        weight: Font.Weight = .regular,
        monospaced: Bool = false
    ) -> Font {
        guard let family = family(for: style, monospaced: monospaced) else {
            return .system(size: size, weight: weight, design: monospaced ? .monospaced : .default)
        }
        let face = family.face(for: weight)
        let font = Font.custom(face.name, fixedSize: size)
        return face.synthesize.map { font.weight($0) } ?? font
    }
}
