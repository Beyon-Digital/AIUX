import SwiftUI
import Testing
@testable import AIUXElements

@Suite struct AIEPrimitivesCoreTests {
    @Test func openStateFollowsAutomaticUntilTheReaderChooses() {
        var state = AIEOpenState(automatic: true)
        #expect(state.isOpen)
        state.automatic = false
        #expect(!state.isOpen)
        state.toggle()
        #expect(state.isOpen)
        #expect(state.userChoice == true)
        state.automatic = true
        state.isOpen = false
        #expect(!state.isOpen)
    }

    @Test func scrollEdgesReportOnlyHiddenContent() {
        #expect(AIEScrollEdges(visibleMin: 0, visibleMax: 100, contentLength: 80)
            == AIEScrollEdges(atStart: true, atEnd: true))
        #expect(AIEScrollEdges(visibleMin: 0, visibleMax: 100, contentLength: 300)
            == AIEScrollEdges(atStart: true, atEnd: false))
        #expect(AIEScrollEdges(visibleMin: 200, visibleMax: 300, contentLength: 300)
            == AIEScrollEdges(atStart: false, atEnd: true))
    }

    @Test func fadeIsTwelvePercentCappedAtForty() {
        #expect(abs(AIEScrollEdges.fadeLength(for: 100) - 12) < 0.001)
        #expect(AIEScrollEdges.fadeLength(for: 1000) == 40)
    }

    @Test func shimmerSweepsInReadingDirection() {
        func offset(_ time: TimeInterval, rtl: Bool) -> CGFloat {
            AIEShimmerMath.bandOffset(time: time, width: 100, band: 40, rightToLeft: rtl)
        }
        #expect(offset(0, rtl: false) == -40)
        #expect(offset(1, rtl: false) == 30)
        #expect(offset(2, rtl: false) == -40)
        #expect(offset(0, rtl: true) == 100)
        #expect(offset(1, rtl: true) == 30)
    }

    @Test func buttonHeightsMatchTheSpec() {
        #expect(AIEButtonSize.allCases.map(\.height) == [40, 32, 24, 40, 32, 24])
    }

    @Test func everyUnfinishedStatusHasSpokenText() {
        #expect(AIETraceStatus.done.accessibilityText == nil)
        for status in AIETraceStatus.allCases where status != .done {
            #expect(status.accessibilityText != nil)
        }
    }

    /// Compile check for the call shapes elements are expected to copy.
    @MainActor @Test func traceCallShapesCompile() {
        _ = AIETrace {
            AIETraceLine(title: "Done")
            AIETraceLine(status: .running, title: "Thinking") { AIESpinner() }
            AIETraceCollapsible(title: "Plain") { Text("a") }
            AIETraceCollapsible(open: .constant(true), icon: .globe, title: "Bound") { Text("a") }
            AIETraceCollapsible(icon: .terminal, title: "Accessory") { Text("a") } accessory: { Text("b") }
            AIETraceCollapsible(title: "Spinner") { Text("a") } icon: { AIESpinner() }
            AIETraceCollapsible(title: "Both") { Text("a") } icon: { AIESpinner() } accessory: { Text("b") }
        }
        _ = Button("Go") {}.buttonStyle(.aie(.outline, size: .sm))
    }
}
