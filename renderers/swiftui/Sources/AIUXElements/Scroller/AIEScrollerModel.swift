import SwiftUI

/// Connects the pure scroll logic to SwiftUI's scroll position.
@MainActor
@Observable
final class AIEScrollerModel<ID: Hashable & Sendable>: AIEScrollControlling {
    private(set) var position: ScrollPosition
    /// Blank room after the last row while a turn is anchored near the top.
    private(set) var spacer: CGFloat = 0
    private(set) var showsButton = false
    private(set) var pinsToEnd: Bool
    /// False only while an initial last-anchor position is being measured.
    private(set) var isPositioned: Bool

    /// Names the coordinate space of the scrolled content.
    nonisolated static var contentSpace: String { "aie.scroller.content" }

    @ObservationIgnored let configuration: AIEScrollerConfiguration
    @ObservationIgnored private var machine: AIEScrollMachine
    @ObservationIgnored private var ids: [ID] = []
    @ObservationIgnored private var anchors: Set<ID> = []
    /// Row frames in content coordinates, so scrolling alone does not change them.
    @ObservationIgnored private var frames: [ID: CGRect] = [:]
    @ObservationIgnored private var visible: Set<ID> = []
    @ObservationIgnored private var metrics: AIEScrollMetrics?
    @ObservationIgnored private var spacerAnchor: ID?
    /// A new anchor is waiting for its first layout before it scrolls into place.
    @ObservationIgnored private var isSettleScheduled = false
    /// The end position has been swapped for a row position (auto scroll off).
    @ObservationIgnored private var isUnpinned = false
    @ObservationIgnored private var controller: AIEScrollController?
    @ObservationIgnored var reduceMotion = false

    private let rowGap = AIESpace.s6
    private let bottomPadding = AIESpace.s4

    private var viewport: CGFloat { metrics?.viewportHeight ?? 0 }
    private var offset: CGFloat { metrics?.offset ?? 0 }

    init(configuration: AIEScrollerConfiguration, lastAnchor: ID?) {
        self.configuration = configuration
        let opensAtAnchor = configuration.defaultPosition == .lastAnchor && lastAnchor != nil
        machine = AIEScrollMachine(
            autoScroll: configuration.autoScroll,
            edgeThreshold: configuration.edgeThreshold,
            startsAtEnd: configuration.defaultPosition == .end
        )
        pinsToEnd = machine.mode == .following
        isPositioned = !opensAtAnchor
        if let lastAnchor, opensAtAnchor {
            position = ScrollPosition(id: lastAnchor, anchor: .top)
            spacerAnchor = lastAnchor
        } else if configuration.defaultPosition == .end {
            position = ScrollPosition(idType: ID.self, edge: .bottom)
        } else {
            // No target: a top edge position snaps past the content padding to
            // the first row.
            position = ScrollPosition(idType: ID.self)
        }
    }

    /// Accepts only the reader's own movement from SwiftUI. It also writes back
    /// each request made in code, and storing an older one while a newer one is
    /// pending makes the two replace each other forever, hanging the main thread.
    func binding(reading current: ScrollPosition) -> Binding<ScrollPosition> {
        Binding {
            current
        } set: { next in
            if next.isPositionedByUser && next != self.position { self.position = next }
        }
    }

    // MARK: - View input

    func attach(_ controller: AIEScrollController?) {
        if self.controller !== controller { self.controller?.detach(self) }
        self.controller = controller
        controller?.attach(self)
        publish()
        publishVisibility()
    }

    func detach() { controller?.detach(self) }

    func appear(ids: [ID], anchors: Set<ID>) {
        if self.ids.isEmpty {
            self.ids = ids
            self.anchors = anchors
            recomputeSpacer()
        } else {
            update(ids: ids, anchors: anchors)
        }
    }

    func update(ids newIDs: [ID], anchors newAnchors: Set<ID>) {
        let change = AIEScrollChange(old: ids, new: newIDs, anchors: newAnchors)
        let wasVisible = ids.filter(visible.contains)
        ids = newIDs
        anchors = newAnchors
        let present = Set(newIDs)
        frames = frames.filter { present.contains($0.key) }
        visible.formIntersection(present)
        if let anchor = spacerAnchor, !present.contains(anchor) { spacerAnchor = nil }

        if change.isReset {
            openAtDefaultPosition()
        } else if let anchor = change.newAnchor {
            spacerAnchor = anchor
            let effect = machine.handle(.newAnchor)
            recomputeSpacer()
            publish()
            if effect == .scrollToEnd { scheduleSettle() }
        } else {
            recomputeSpacer()
            // The end stays put by itself; anywhere else must be pinned to a row.
            if change.isPrepend && machine.mode == .released { hold(wasVisible) }
        }
        publishVisibility()
    }

    /// Completes a last-anchor opening once the rows have real heights.
    func finishOpening() {
        guard !isPositioned else { return }
        recomputeSpacer()
        // Set before scrolling: a short last turn rendered blank when the jump ran while unpositioned.
        isPositioned = true
        if let anchor = spacerAnchor {
            if spacer > 0 {
                apply(machine.handle(.jumpToEnd), animated: false)
            } else {
                _ = machine.handle(.jumpedAway)
                jump(to: anchor, animated: false)
            }
        }
        publish()
    }

    func geometryChanged(_ next: AIEScrollMetrics) {
        let resized = viewport != next.viewportHeight
        metrics = next
        if resized { recomputeSpacer() }
        let effect = machine.handle(.geometry(next))
        if !isSettleScheduled { apply(effect, animated: machine.mode == .settling) }
        settleIfPossible()
        unpinEndIfNotFollowing()
        publish()
        publishVisibility()
    }

    func phaseChanged(_ phase: ScrollPhase) {
        let mapped: AIEScrollMachine.Phase = switch phase {
        case .idle: .idle
        case .animating: .programmatic
        default: .user
        }
        let effect = machine.handle(.phase(mapped))
        if !isSettleScheduled { apply(effect, animated: false) }
        settleIfPossible()
        unpinEndIfNotFollowing()
        publish()
    }

    func rowFrameChanged(_ id: ID, _ frame: CGRect) {
        let resized = frames[id]?.height != frame.height
        frames[id] = frame
        if resized { recomputeSpacer() }
        if anchors.contains(id) { publishVisibility() }
    }

    func visibilityChanged(_ visibleIDs: [ID]) {
        visible = Set(visibleIDs)
        unpinEndIfNotFollowing()
        publishVisibility()
    }

    // MARK: - Commands

    func scrollToEnd() {
        apply(machine.handle(.jumpToEnd), animated: true)
        publish()
    }

    func scrollToStart() {
        _ = machine.handle(.jumpedAway)
        publish()
        // An animation with nowhere to go never reports idle (see `moveToEnd`).
        move(animated: offset >= 1) { $0.scrollTo(edge: .top) }
    }

    func scrollToMessage(_ id: AnyHashable) -> Bool {
        guard let id = id.base as? ID, ids.contains(id) else { return false }
        _ = machine.handle(.jumpedAway)
        publish()
        jump(to: id, animated: true)
        return true
    }

    // MARK: - Private

    private func openAtDefaultPosition() {
        frames = [:]
        spacerAnchor = nil
        machine.reset(startsAtEnd: configuration.defaultPosition == .end)
        switch configuration.defaultPosition {
        case .start:
            recomputeSpacer()
            _ = machine.handle(.jumpedAway)
            move(animated: false) { $0.scrollTo(edge: .top) }
        case .end:
            recomputeSpacer()
            if configuration.autoScroll { _ = machine.handle(.jumpToEnd) }
            move(animated: false) { $0.scrollTo(edge: .bottom) }
        case .lastAnchor:
            spacerAnchor = ids.last(where: anchors.contains)
            recomputeSpacer()
            if let anchor = spacerAnchor {
                isPositioned = false
                move(animated: false) { $0.scrollTo(id: anchor, anchor: .top) }
            } else {
                _ = machine.handle(.jumpToEnd)
                move(animated: false) { $0.scrollTo(edge: .bottom) }
            }
        }
        publish()
    }

    private func recomputeSpacer() {
        var next: CGFloat = 0
        if let anchor = spacerAnchor, let start = ids.lastIndex(of: anchor) {
            let turn = ids[start...]
            let height = turn.reduce(0) { $0 + (frames[$1]?.height ?? 0) }
                + rowGap * CGFloat(turn.count - 1) + bottomPadding
            next = AIEScrollerMath.spacer(
                viewport: viewport, turnHeight: height, peek: configuration.previousItemPeek
            )
        }
        if abs(spacer - next) >= 0.5 { spacer = next }
    }

    /// Scrolls to a new anchor once, after its row and spacer have been laid out.
    private func scheduleSettle() {
        guard !isSettleScheduled else { return }
        isSettleScheduled = true
        Task { @MainActor [weak self] in
            await Task.yield()
            guard let self else { return }
            self.isSettleScheduled = false
            if self.machine.mode != .released { self.moveToEnd(animated: true) }
        }
    }

    private func settleIfPossible() {
        guard machine.mode == .settling, !isSettleScheduled, machine.phase == .idle,
              machine.isAtEnd, let anchor = spacerAnchor, frames[anchor] != nil else { return }
        _ = machine.handle(.anchorSettled)
    }

    /// SwiftUI keeps an end position, including the initial one, at the end as
    /// content grows. Without auto scroll, pin a visible row once it has arrived.
    private func unpinEndIfNotFollowing() {
        guard !configuration.autoScroll, !isUnpinned, !isSettleScheduled,
              machine.mode == .released, machine.phase == .idle, machine.isAtEnd,
              // The row positions must already describe the end.
              let last = ids.last, let frame = frames[last],
              frame.maxY - offset <= viewport + 0.5 else { return }
        isUnpinned = hold(ids.filter(visible.contains))
    }

    /// Keeps a row where it is on screen while content around it changes.
    @discardableResult
    private func hold(_ candidates: [ID]) -> Bool {
        for id in candidates {
            // A row exactly as tall as the viewport cannot express an offset.
            guard ids.contains(id), let frame = frames[id],
                  abs(viewport - frame.height) >= 1 else { continue }
            let y = (frame.minY - offset) / (viewport - frame.height)
            move(animated: false) { $0.scrollTo(id: id, anchor: UnitPoint(x: 0.5, y: y)) }
            return true
        }
        return false
    }

    private func jump(to id: ID, animated: Bool) {
        let y = AIEScrollerMath.jumpUnitY(
            viewport: viewport, rowHeight: frames[id]?.height, peek: configuration.previousItemPeek
        )
        var arrived = false
        if let frame = frames[id] {
            arrived = abs(frame.minY - offset - y * (viewport - frame.height)) < 1
        }
        move(animated: animated && !arrived) { $0.scrollTo(id: id, anchor: UnitPoint(x: 0.5, y: y)) }
    }

    private func apply(_ effect: AIEScrollMachine.Effect, animated: Bool) {
        if effect == .scrollToEnd { moveToEnd(animated: animated) }
    }

    private func moveToEnd(animated: Bool) {
        // An animation with nowhere to go never reports idle, and the scroll
        // view ignores later requests until it does.
        let arrived = (metrics?.distanceFromEnd ?? .infinity) < 1
        if arrived && position.edge == .bottom { return }
        move(animated: animated && !arrived) { $0.scrollTo(edge: .bottom) }
    }

    private func move(animated: Bool, _ change: (inout ScrollPosition) -> Void) {
        isUnpinned = false
        var transaction = Transaction()
        if animated && !reduceMotion {
            transaction.animation = .easeOut(duration: AIEMotion.base)
        } else {
            transaction.disablesAnimations = true
        }
        withTransaction(transaction) { change(&position) }
    }

    private func publish() {
        let button = isPositioned && machine.showsScrollToEnd
        if showsButton != button { showsButton = button }
        let pins = machine.mode == .following
        if pinsToEnd != pins { pinsToEnd = pins }
        controller?.publish(isAtStart: machine.isAtStart, isAtEnd: machine.isAtEnd)
    }

    private func publishVisibility() {
        guard let controller else { return }
        let ordered = ids.filter(visible.contains)
        let current = AIEScrollerMath.currentAnchor(
            ids: ids, anchors: anchors, visible: visible,
            readingLine: configuration.previousItemPeek + configuration.edgeThreshold,
            top: { id in self.frames[id].map { $0.minY - self.offset } }
        )
        controller.publish(
            visibleIDs: ordered.map { AnyHashable($0) },
            currentAnchorID: current.map { AnyHashable($0) }
        )
    }
}
