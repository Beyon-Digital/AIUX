import SwiftUI

/// A rotating loader-circle. Static under reduced motion.
public struct AIESpinner: View {
    private let size: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(size: CGFloat = AIESize.icon) {
        self.size = size
    }

    public var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { context in
            // One turn per second.
            let turn = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1)
            AIEIcon(.loaderCircle, size: size)
                .rotationEffect(.degrees(reduceMotion ? 0 : turn * 360))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Loading")
    }
}
