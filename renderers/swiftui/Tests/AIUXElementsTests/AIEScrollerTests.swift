import SwiftUI
import XCTest
@testable import AIUXElements

final class AIEScrollerTests: XCTestCase {
    private func machine(autoScroll: Bool = true, startsAtEnd: Bool = true) -> AIEScrollMachine {
        AIEScrollMachine(autoScroll: autoScroll, edgeThreshold: 8, startsAtEnd: startsAtEnd)
    }

    private func geometry(
        _ offset: CGFloat, content: CGFloat = 2000, viewport: CGFloat = 600
    ) -> AIEScrollMachine.Event {
        .geometry(AIEScrollMetrics(offset: offset, contentHeight: content, viewportHeight: viewport))
    }

    // MARK: - Following

    func testFollowsGrowthAtTheEnd() {
        var m = machine()
        _ = m.handle(geometry(1400))
        XCTAssertEqual(m.handle(geometry(1400, content: 2040)), .scrollToEnd)
        XCTAssertEqual(m.mode, .following)
        XCTAssertFalse(m.showsScrollToEnd, "no flash while the follow scroll catches up")
    }

    func testFollowsViewportResize() {
        var m = machine()
        _ = m.handle(geometry(1400))
        XCTAssertEqual(m.handle(geometry(1400, viewport: 300)), .scrollToEnd)
    }

    func testNoScrollWhenGrowthIsAlreadyPinned() {
        var m = machine()
        _ = m.handle(geometry(1400))
        XCTAssertEqual(m.handle(geometry(1440, content: 2040)), .none)
    }

    func testDragReleasesAndGrowthIsIgnored() {
        var m = machine()
        _ = m.handle(geometry(1400))
        _ = m.handle(.phase(.user))
        XCTAssertEqual(m.handle(geometry(1400, content: 2100)), .none)
        _ = m.handle(geometry(900, content: 2100))
        _ = m.handle(.phase(.idle))
        XCTAssertEqual(m.mode, .released)
        XCTAssertTrue(m.showsScrollToEnd)
        XCTAssertEqual(m.handle(geometry(900, content: 2200)), .none)
    }

    func testReturningToTheEndResumes() {
        var m = machine(startsAtEnd: false)
        _ = m.handle(geometry(500))
        _ = m.handle(.phase(.user))
        _ = m.handle(geometry(1395))
        XCTAssertEqual(m.mode, .released, "not while the finger is down")
        _ = m.handle(.phase(.idle))
        XCTAssertEqual(m.mode, .following)
    }

    func testEdgeThreshold() {
        var m = machine(startsAtEnd: false)
        _ = m.handle(geometry(1391))
        XCTAssertFalse(m.isAtEnd)
        XCTAssertEqual(m.mode, .released)
        _ = m.handle(geometry(1392))
        XCTAssertTrue(m.isAtEnd)
        XCTAssertEqual(m.mode, .following)
        _ = m.handle(geometry(8))
        XCTAssertTrue(m.isAtStart)
        _ = m.handle(geometry(9))
        XCTAssertFalse(m.isAtStart)
    }

    func testScrollWithoutPhaseReleases() {
        var m = machine()
        _ = m.handle(geometry(1400))
        XCTAssertEqual(m.handle(geometry(1300)), .none)
        XCTAssertEqual(m.mode, .released)
        _ = m.handle(geometry(1400))
        XCTAssertEqual(m.mode, .following, "keyboard return to the end resumes")
    }

    func testUnmeasuredGeometryIsIgnored() {
        var m = machine(startsAtEnd: false)
        _ = m.handle(geometry(0, content: 0, viewport: 0))
        XCTAssertNil(m.metrics)
        XCTAssertEqual(m.mode, .released)
    }

    func testShortContentFollowsOnceItGrows() {
        var m = machine(startsAtEnd: false)
        _ = m.handle(geometry(0, content: 200))
        XCTAssertEqual(m.handle(geometry(0, content: 900)), .scrollToEnd)
    }

    // MARK: - Commands

    func testButtonResumes() {
        var m = machine(startsAtEnd: false)
        _ = m.handle(geometry(500))
        XCTAssertEqual(m.handle(.jumpToEnd), .scrollToEnd)
        XCTAssertEqual(m.mode, .following)
    }

    func testJumpAwayFromTheEndStaysReleased() {
        var m = machine()
        _ = m.handle(geometry(1400))
        _ = m.handle(.jumpedAway)
        _ = m.handle(.phase(.programmatic))
        // The first animation frames are still within the edge threshold.
        _ = m.handle(geometry(1396))
        XCTAssertEqual(m.mode, .released)
        _ = m.handle(geometry(200))
        XCTAssertEqual(m.handle(.phase(.idle)), .none)
        XCTAssertEqual(m.mode, .released)
    }

    func testGrowthDuringAnimationIsCorrectedAfterIt() {
        var m = machine(startsAtEnd: false)
        _ = m.handle(geometry(500))
        _ = m.handle(.jumpToEnd)
        _ = m.handle(.phase(.programmatic))
        XCTAssertEqual(m.handle(geometry(900, content: 2100)), .none)
        _ = m.handle(geometry(1400, content: 2100))
        XCTAssertEqual(m.handle(.phase(.idle)), .scrollToEnd)
    }

    // MARK: - Auto scroll off

    func testWithoutAutoScrollNothingFollows() {
        var m = machine(autoScroll: false)
        _ = m.handle(geometry(1400))
        XCTAssertEqual(m.handle(geometry(1400, content: 2100)), .none)
        XCTAssertTrue(m.showsScrollToEnd)
        XCTAssertEqual(m.handle(.jumpToEnd), .scrollToEnd)
        XCTAssertEqual(m.mode, .released)
    }

    func testAnchorSettlesWithoutAutoScrollThenHolds() {
        var m = machine(autoScroll: false)
        _ = m.handle(geometry(1400))
        XCTAssertEqual(m.handle(.newAnchor), .scrollToEnd)
        XCTAssertEqual(m.handle(geometry(1400, content: 2500)), .scrollToEnd)
        _ = m.handle(geometry(1900, content: 2500))
        _ = m.handle(.anchorSettled)
        XCTAssertEqual(m.mode, .released)
        XCTAssertEqual(m.handle(geometry(1900, content: 2600)), .none)
    }

    // MARK: - Anchors

    func testNewAnchorSettlesEvenWhenReleasedThenFollows() {
        var m = machine(startsAtEnd: false)
        _ = m.handle(geometry(500))
        XCTAssertEqual(m.handle(.newAnchor), .scrollToEnd)
        XCTAssertEqual(m.mode, .settling)
        _ = m.handle(.anchorSettled)
        XCTAssertEqual(m.mode, .following)
    }

    func testNewAnchorDoesNotFightADrag() {
        var m = machine()
        _ = m.handle(.phase(.user))
        XCTAssertEqual(m.handle(.newAnchor), .none)
        XCTAssertEqual(m.mode, .released)
    }

    func testResetForgetsGeometry() {
        var m = machine()
        _ = m.handle(geometry(100))
        m.reset(startsAtEnd: true)
        XCTAssertNil(m.metrics)
        XCTAssertEqual(m.mode, .following)
    }

    // MARK: - Item changes

    private func change(_ old: [Int], _ new: [Int], anchors: Set<Int> = []) -> AIEScrollChange<Int> {
        AIEScrollChange(old: old, new: new, anchors: anchors)
    }

    func testClassifiesChanges() {
        XCTAssertEqual(change([], [1]), .init(isReset: true))
        XCTAssertEqual(change([1], []), .init(isReset: true))
        XCTAssertEqual(change([1, 2], [8, 9], anchors: [8]), .init(isReset: true))
        XCTAssertEqual(change([3, 4], [1, 2, 3, 4], anchors: [1]), .init(isPrepend: true))
        XCTAssertEqual(change([1, 2], [1, 2, 3, 4], anchors: [1, 3]), .init(newAnchor: 3))
        XCTAssertEqual(change([1, 2], [1, 2, 3], anchors: [1]), .init())
        XCTAssertEqual(change([3, 4], [1, 3, 4, 5], anchors: [1, 5]),
                       .init(isPrepend: true, newAnchor: 5))
        XCTAssertEqual(change([1, 2, 3], [1, 3], anchors: [3]), .init())
    }

    // MARK: - Geometry maths

    func testSpacer() {
        XCTAssertEqual(AIEScrollerMath.spacer(viewport: 600, turnHeight: 100, peek: 64), 436)
        XCTAssertEqual(AIEScrollerMath.spacer(viewport: 600, turnHeight: 536, peek: 64), 0)
        XCTAssertEqual(AIEScrollerMath.spacer(viewport: 600, turnHeight: 900, peek: 64), 0)
    }

    func testJumpAnchorLeavesThePeek() {
        let y = AIEScrollerMath.jumpUnitY(viewport: 600, rowHeight: 100, peek: 64)
        XCTAssertEqual(y * (600 - 100), 64, accuracy: 0.001)
        XCTAssertEqual(AIEScrollerMath.jumpUnitY(viewport: 600, rowHeight: 580, peek: 64), 0)
        XCTAssertEqual(AIEScrollerMath.jumpUnitY(viewport: 600, rowHeight: nil, peek: 64), 0)
    }

    func testCurrentAnchor() {
        func current(_ visible: Set<Int>, tops: [Int: CGFloat] = [:]) -> Int? {
            AIEScrollerMath.currentAnchor(
                ids: [1, 2, 3, 4], anchors: [1, 3], visible: visible, readingLine: 72,
                top: { tops[$0] }
            )
        }
        XCTAssertNil(current([]))
        XCTAssertEqual(current([2]), 1)
        // Settled with a peek of the previous reply.
        XCTAssertEqual(current([2, 3, 4], tops: [3: 64]), 3)
        // The next question is only at the bottom of the screen.
        XCTAssertEqual(current([2, 3], tops: [3: 500]), 1)
    }

    // MARK: - Public surface

    func testConfigurationDefaults() {
        let configuration = AIEScrollerConfiguration()
        XCTAssertTrue(configuration.autoScroll)
        XCTAssertEqual(configuration.defaultPosition, .end)
        XCTAssertEqual(configuration.previousItemPeek, 64)
        XCTAssertEqual(configuration.edgeThreshold, 8)
    }

    /// Storing SwiftUI's echo of an older request loops forever on device.
    @MainActor
    func testEchoOfAScrollMadeInCodeIsNotStored() {
        let model = AIEScrollerModel<Int>(configuration: .init(), lastAnchor: nil)
        let current = model.position
        var stale = ScrollPosition(idType: Int.self)
        stale.scrollTo(edge: .top)
        model.binding(reading: current).wrappedValue = stale
        XCTAssertEqual(model.position, current)
    }

    @MainActor
    func testDetachedControllerDoesNothing() {
        let controller = AIEScrollController()
        XCTAssertFalse(controller.scrollToMessage("missing"))
        XCTAssertTrue(controller.isAtEnd)
    }
}
