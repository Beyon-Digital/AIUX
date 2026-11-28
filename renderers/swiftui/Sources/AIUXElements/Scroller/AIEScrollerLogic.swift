import CoreGraphics

// Pure decision logic for `AIEMessageScroller`. No SwiftUI, so it is unit tested directly.

/// Vertical scroll geometry, measured from the start of the content.
struct AIEScrollMetrics: Equatable, Sendable {
    var offset: CGFloat
    var contentHeight: CGFloat
    var viewportHeight: CGFloat

    var distanceFromEnd: CGFloat { max(0, contentHeight - viewportHeight - offset) }
    var isMeasured: Bool { contentHeight > 0 && viewportHeight > 0 }

    func hasSameSize(as other: AIEScrollMetrics) -> Bool {
        abs(contentHeight - other.contentHeight) < 0.5 && abs(viewportHeight - other.viewportHeight) < 0.5
    }
}

/// Decides whether the scroller follows the end of the content.
struct AIEScrollMachine: Equatable, Sendable {
    enum Mode: Equatable, Sendable {
        /// Pinned to the live edge.
        case following
        /// Moving a new anchor row into place.
        case settling
        /// The reader owns the position.
        case released
    }

    enum Phase: Equatable, Sendable {
        case idle
        /// Touch, drag or momentum.
        case user
        /// An animated scroll started in code.
        case programmatic
    }

    enum Event: Equatable, Sendable {
        case phase(Phase)
        case geometry(AIEScrollMetrics)
        case newAnchor
        case anchorSettled
        /// A jump to the start or to a message.
        case jumpedAway
        /// The button or `scrollToEnd()`.
        case jumpToEnd
    }

    enum Effect: Equatable, Sendable {
        case none
        case scrollToEnd
    }

    let autoScroll: Bool
    let edgeThreshold: CGFloat
    private(set) var mode: Mode
    private(set) var phase: Phase = .idle
    private(set) var metrics: AIEScrollMetrics?
    private(set) var isAtStart = true
    private(set) var isAtEnd = true

    init(autoScroll: Bool, edgeThreshold: CGFloat, startsAtEnd: Bool) {
        self.autoScroll = autoScroll
        self.edgeThreshold = edgeThreshold
        mode = autoScroll && startsAtEnd ? .following : .released
    }

    var showsScrollToEnd: Bool { mode == .released && !isAtEnd }

    private var resumed: Mode { autoScroll ? .following : .released }

    /// Starts over for a different conversation, keeping the measured geometry.
    mutating func reset(startsAtEnd: Bool) {
        mode = autoScroll && startsAtEnd ? .following : .released
        phase = .idle
        metrics = nil
    }

    mutating func handle(_ event: Event) -> Effect {
        switch event {
        case .phase(let next):
            let previous = phase
            phase = next
            switch next {
            case .user:
                mode = .released
            case .idle:
                if previous == .user {
                    if isAtEnd { mode = resumed }
                } else if mode != .released && !isAtEnd {
                    // Content moved while an animated scroll was running.
                    return .scrollToEnd
                }
            case .programmatic:
                break
            }
            return .none

        case .geometry(let next):
            guard next.isMeasured else { return .none }
            let previous = metrics
            let wasAtEnd = previous != nil && isAtEnd
            metrics = next
            isAtStart = next.offset <= edgeThreshold
            isAtEnd = next.distanceFromEnd <= edgeThreshold
            let resized = previous.map { !next.hasSameSize(as: $0) } ?? true

            // Wheel, keyboard and accessibility scrolls may report no phase:
            // moving back while nothing changed size means the reader did it.
            if let previous, !resized, phase != .programmatic, !isAtEnd,
               next.offset < previous.offset - 0.5 {
                mode = .released
            }
            // The reader came back to the end.
            if mode == .released, phase != .user, isAtEnd, !wasAtEnd {
                mode = resumed
            }
            // Never fight the reader or restart a running animation.
            let behind = next.distanceFromEnd > 0.5
            return mode != .released && phase == .idle && resized && behind ? .scrollToEnd : .none

        case .newAnchor:
            guard phase != .user else { return .none }
            mode = .settling
            return .scrollToEnd

        case .anchorSettled:
            if mode == .settling { mode = resumed }
            return .none

        case .jumpedAway:
            mode = .released
            return .none

        case .jumpToEnd:
            mode = resumed
            return .scrollToEnd
        }
    }
}

/// What changed between two versions of the item list.
struct AIEScrollChange<ID: Hashable>: Equatable {
    /// First content, emptied, or an unrelated conversation.
    var isReset = false
    var isPrepend = false
    /// An anchor row appended after everything that was already there.
    var newAnchor: ID?

    init(isReset: Bool = false, isPrepend: Bool = false, newAnchor: ID? = nil) {
        self.isReset = isReset
        self.isPrepend = isPrepend
        self.newAnchor = newAnchor
    }

    init(old: [ID], new: [ID], anchors: Set<ID>) {
        let known = Set(old)
        guard let first = new.firstIndex(where: known.contains),
              let last = new.lastIndex(where: known.contains) else {
            isReset = true
            return
        }
        isPrepend = first > new.startIndex
        newAnchor = new[(last + 1)...].last(where: anchors.contains)
    }
}

enum AIEScrollerMath {
    /// Room below the last turn so its anchor row can reach the top.
    static func spacer(viewport: CGFloat, turnHeight: CGFloat, peek: CGFloat) -> CGFloat {
        max(0, viewport - turnHeight - peek)
    }

    /// The `UnitPoint.y` that puts a row's top `peek` below the top of the viewport.
    /// SwiftUI aligns the same fraction of the row and of the viewport, so
    /// `rowTop = y * (viewport - rowHeight)`. A row too tall for that aligns to the top.
    static func jumpUnitY(viewport: CGFloat, rowHeight: CGFloat?, peek: CGFloat) -> CGFloat {
        guard let rowHeight, viewport - rowHeight > peek else { return 0 }
        return peek / (viewport - rowHeight)
    }

    /// The anchor of the turn being read: the last visible anchor at or above
    /// `readingLine`, otherwise the one that introduced the first visible row.
    static func currentAnchor<ID: Hashable>(
        ids: [ID], anchors: Set<ID>, visible: Set<ID>, readingLine: CGFloat, top: (ID) -> CGFloat?
    ) -> ID? {
        guard let first = ids.firstIndex(where: visible.contains) else { return nil }
        let reached = ids[first...].last {
            anchors.contains($0) && visible.contains($0) && (top($0) ?? .infinity) <= readingLine
        }
        return reached
            ?? ids[...first].last(where: anchors.contains)
            ?? ids[first...].first { anchors.contains($0) && visible.contains($0) }
    }
}
