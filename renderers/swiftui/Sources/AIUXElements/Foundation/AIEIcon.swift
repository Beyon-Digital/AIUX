import SwiftUI

/// A Lucide icon drawn in code. Uses the current foreground style.
/// Decorative by default: label the enclosing control, not the icon.
public struct AIEIcon: View {
    private let name: AIEIconName
    @ScaledMetric private var size: CGFloat

    public init(_ name: AIEIconName, size: CGFloat = AIESize.icon) {
        self.name = name
        _size = ScaledMetric(wrappedValue: size, relativeTo: .body)
    }

    public var body: some View {
        name.path
            .applying(CGAffineTransform(scaleX: size / 24, y: size / 24))
            .stroke(style: StrokeStyle(lineWidth: 2 * size / 24, lineCap: .round, lineJoin: .round))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
