import Observation

@MainActor
protocol AIEScrollControlling: AnyObject {
    func scrollToEnd()
    func scrollToStart()
    func scrollToMessage(_ id: AnyHashable) -> Bool
}

/// Reads and drives one `AIEMessageScroller` from outside it.
///
/// Calls made while no scroller is on screen do nothing.
@MainActor
@Observable
public final class AIEScrollController {
    public private(set) var isAtStart = true
    public private(set) var isAtEnd = true
    /// The anchor row of the turn being read.
    public private(set) var currentAnchorID: AnyHashable?
    /// Rows on screen, in list order.
    public private(set) var visibleIDs: [AnyHashable] = []

    @ObservationIgnored private weak var target: (any AIEScrollControlling)?

    public nonisolated init() {}

    public func scrollToEnd() { target?.scrollToEnd() }

    public func scrollToStart() { target?.scrollToStart() }

    /// - Returns: `false` when no row has this id.
    @discardableResult
    public func scrollToMessage(_ id: some Hashable) -> Bool {
        target?.scrollToMessage(AnyHashable(id)) ?? false
    }

    func attach(_ target: any AIEScrollControlling) { self.target = target }

    func detach(_ target: any AIEScrollControlling) {
        if self.target === target { self.target = nil }
    }

    // Only publish real changes, so observers are not invalidated on every frame.
    func publish(isAtStart: Bool, isAtEnd: Bool) {
        if self.isAtStart != isAtStart { self.isAtStart = isAtStart }
        if self.isAtEnd != isAtEnd { self.isAtEnd = isAtEnd }
    }

    func publish(visibleIDs: [AnyHashable], currentAnchorID: AnyHashable?) {
        if self.visibleIDs != visibleIDs { self.visibleIDs = visibleIDs }
        if self.currentAnchorID != currentAnchorID { self.currentAnchorID = currentAnchorID }
    }
}
