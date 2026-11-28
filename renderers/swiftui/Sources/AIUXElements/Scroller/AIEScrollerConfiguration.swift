import CoreGraphics

/// Behaviour of `AIEMessageScroller`.
public struct AIEScrollerConfiguration: Equatable, Sendable {
    /// Where a conversation opens.
    public enum Position: Equatable, Sendable {
        case start
        case end
        /// The last anchor row near the top, below a peek of the previous row.
        case lastAnchor
    }

    /// Follow new content while the reader is at the end.
    public var autoScroll: Bool
    public var defaultPosition: Position
    /// Space left above a settled anchor row.
    public var previousItemPeek: CGFloat
    /// Distance from either edge that still counts as being there.
    public var edgeThreshold: CGFloat

    public init(
        autoScroll: Bool = true,
        defaultPosition: Position = .end,
        previousItemPeek: CGFloat = AIESize.scrollPeek,
        edgeThreshold: CGFloat = AIESize.scrollEdge
    ) {
        self.autoScroll = autoScroll
        self.defaultPosition = defaultPosition
        self.previousItemPeek = previousItemPeek
        self.edgeThreshold = edgeThreshold
    }
}
