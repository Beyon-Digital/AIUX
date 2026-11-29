import SwiftUI

public extension View {
    /// A highlight sweeping across text in reading direction. Off under reduced motion.
    /// `Text("Thinking").aieShimmer(active: isStreaming)`
    func aieShimmer(active: Bool = true) -> some View {
        modifier(AIEShimmerModifier(active: active))
    }
}

enum AIEShimmerMath {
    /// Left edge of the highlight band, measured from the physical left of the text.
    static func bandOffset(time: TimeInterval, width: CGFloat, band: CGFloat, rightToLeft: Bool) -> CGFloat {
        let progress = time.truncatingRemainder(dividingBy: AIEMotion.shimmer) / AIEMotion.shimmer
        let leftToRight = -band + CGFloat(progress) * (width + band)
        return rightToLeft ? width - band - leftToRight : leftToRight
    }
}

private struct AIEShimmerModifier: ViewModifier {
    let active: Bool

    @AIEColors private var colors
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var layoutDirection

    func body(content: Content) -> some View {
        // The condition sits inside the overlay so toggling never resets the content.
        content.overlay {
            if active && !reduceMotion {
                let rightToLeft = layoutDirection == .rightToLeft
                TimelineView(.animation) { context in
                    GeometryReader { geometry in
                        let width = geometry.size.width
                        let band = max(width * 0.4, AIESpace.s6)
                        LinearGradient(
                            colors: [
                                colors.background.opacity(0),
                                colors.background.opacity(0.7),
                                colors.background.opacity(0),
                            ],
                            startPoint: .leading, endPoint: .trailing
                        )
                        .frame(width: band)
                        .offset(x: AIEShimmerMath.bandOffset(
                            time: context.date.timeIntervalSinceReferenceDate,
                            width: width, band: band, rightToLeft: rightToLeft))
                    }
                }
                .environment(\.layoutDirection, .leftToRight)
                .mask { content }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
        }
    }
}
