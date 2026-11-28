import SwiftUI

/// Determinate progress bar, 8 pt high. `value` is clamped to 0...1.
/// `label` names the bar for VoiceOver; the percentage is spoken as its value.
///
///     AIEProgress(value: 0.4, label: "Context used")
public struct AIEProgress: View {
    private let value: Double
    private let label: String

    @AIEColors private var colors

    public init(value: Double, label: String) {
        self.value = value
        self.label = label
    }

    /// Clamps to 0...1. NaN reads as 0.
    static func normalized(_ value: Double) -> Double {
        if value.isNaN { return 0 }
        return min(max(value, 0), 1)
    }

    public var body: some View {
        let fraction = Self.normalized(value)
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(colors.muted)
                Capsule()
                    .fill(colors.primary)
                    .frame(width: geometry.size.width * fraction)
            }
        }
        .frame(height: AIESpace.s2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue("\(Int((fraction * 100).rounded())) percent")
    }
}
