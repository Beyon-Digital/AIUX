import SwiftUI

public extension View {
    /// Apply to a `ScrollView`. Fades only the edges that have more content.
    /// `ScrollView(.horizontal) { ... }.aieScrollFade(.horizontal)`
    func aieScrollFade(_ axis: Axis = .vertical) -> some View {
        modifier(AIETrackedScrollFade(axis: axis))
    }

    /// For callers that track scroll position themselves. An edge fades when its flag is false.
    func aieScrollFade(_ axis: Axis = .vertical, atStart: Bool, atEnd: Bool) -> some View {
        mask {
            GeometryReader { geometry in
                let length = axis == .vertical ? geometry.size.height : geometry.size.width
                let edge = length > 0 ? AIEScrollEdges.fadeLength(for: length) / length : 0
                // Only the alpha of these colours is used.
                LinearGradient(
                    stops: [
                        .init(color: atStart ? .black : .clear, location: 0),
                        .init(color: .black, location: edge),
                        .init(color: .black, location: 1 - edge),
                        .init(color: atEnd ? .black : .clear, location: 1),
                    ],
                    startPoint: axis == .vertical ? .top : .leading,
                    endPoint: axis == .vertical ? .bottom : .trailing
                )
            }
        }
    }
}

struct AIEScrollEdges: Equatable {
    var atStart: Bool
    var atEnd: Bool

    init(atStart: Bool = true, atEnd: Bool = true) {
        self.atStart = atStart
        self.atEnd = atEnd
    }

    init(visibleMin: CGFloat, visibleMax: CGFloat, contentLength: CGFloat) {
        // Half a point of tolerance absorbs pixel rounding.
        atStart = visibleMin <= 0.5
        atEnd = visibleMax >= contentLength - 0.5
    }

    /// 12% of the length, capped at 40 pt.
    static func fadeLength(for length: CGFloat) -> CGFloat {
        min(length * 0.12, 40)
    }
}

private struct AIETrackedScrollFade: ViewModifier {
    let axis: Axis
    @State private var edges = AIEScrollEdges()

    func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: AIEScrollEdges.self) { geometry in
                let visible = geometry.visibleRect
                return axis == .vertical
                    ? AIEScrollEdges(visibleMin: visible.minY, visibleMax: visible.maxY,
                                     contentLength: geometry.contentSize.height)
                    : AIEScrollEdges(visibleMin: visible.minX, visibleMax: visible.maxX,
                                     contentLength: geometry.contentSize.width)
            } action: { _, new in
                edges = new
            }
            .aieScrollFade(axis, atStart: edges.atStart, atEnd: edges.atEnd)
    }
}
