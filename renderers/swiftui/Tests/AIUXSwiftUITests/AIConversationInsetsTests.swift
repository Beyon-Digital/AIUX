#if os(macOS)
import AppKit
import SwiftUI
import XCTest
@testable import AIUXSwiftUI
import AIUXElements

/// The edges a host covers with its own chrome, checked on the hosted view.
@MainActor
final class AIConversationInsetsTests: XCTestCase {
    private let size = NSSize(width: 420, height: 640)

    private func store(messages: Int) -> AIUXSessionStore {
        let backend = AIUXSessionStoreTests.FakeBackend()
        let rows = (0..<messages).map {
            #"{"id":"m\#($0)","role":"assistant","status":"complete","parts":[{"type":"text","id":"p","text":"Line \#($0)"}]}"#
        }
        backend.snapshotJson = #"{"sessionId":"s","messages":[\#(rows.joined(separator: ","))]}"#
        return AIUXSessionStore(backend: backend)
    }

    private func host(_ view: AIConversation) -> NSHostingView<AIConversation> {
        let hosting = NSHostingView(rootView: view)
        hosting.frame = NSRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: hosting.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = hosting
        addTeardownBlock { @MainActor in window.contentView = nil }
        for _ in 0..<3 {
            hosting.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.15))
        }
        return hosting
    }

    private func scrollView(in view: NSView) -> NSScrollView? {
        if let scroll = view as? NSScrollView { return scroll }
        return view.subviews.lazy.compactMap { self.scrollView(in: $0) }.first
    }

    /// The middle of everything drawn in a colour other than the background's,
    /// in points from the top.
    private func inkCentre(of view: NSView) throws -> CGFloat {
        let bitmap = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: bitmap)
        let background = try XCTUnwrap(bitmap.colorAt(x: 1, y: 1))
        let inked = (0..<bitmap.pixelsHigh).filter { y in
            (0..<bitmap.pixelsWide).contains { x in
                guard let colour = bitmap.colorAt(x: x, y: y) else { return false }
                return abs(colour.brightnessComponent - background.brightnessComponent) > 0.2
            }
        }
        let first = try XCTUnwrap(inked.first)
        let last = try XCTUnwrap(inked.last)
        return CGFloat(first + last) / 2 * view.bounds.height / CGFloat(bitmap.pixelsHigh)
    }

    func testTheEmptyStateIsCentredBetweenTheCoveredEdges() throws {
        let plain = try inkCentre(of: host(AIConversation(store: store(messages: 0), showsComposer: false)))
        XCTAssertEqual(plain, size.height / 2, accuracy: 8)

        let covered = try inkCentre(of: host(AIConversation(
            store: store(messages: 0), showsComposer: false, topInset: 80, bottomInset: 240
        )))
        XCTAssertEqual(covered, 80 + (size.height - 320) / 2, accuracy: 8)
    }

    func testMessagesScrollUnderTheCoveredEdgesAndCanClearThem() throws {
        let hosting = host(AIConversation(
            store: store(messages: 40), showsComposer: false, topInset: 80, bottomInset: 120
        ))
        let scroll = try XCTUnwrap(scrollView(in: hosting))
        // The list keeps the whole view, and only its content is held back.
        XCTAssertEqual(scroll.convert(scroll.bounds, to: hosting).height, size.height, accuracy: 1)
        XCTAssertEqual(scroll.contentInsets.top, 80, accuracy: 1)
        XCTAssertEqual(scroll.contentInsets.bottom, 120, accuracy: 1)
    }

    func testAHostThatCoversNothingChangesNothing() throws {
        let hosting = host(AIConversation(store: store(messages: 40), showsComposer: false))
        let scroll = try XCTUnwrap(scrollView(in: hosting))
        XCTAssertEqual(scroll.contentInsets.top, 0, accuracy: 1)
        XCTAssertEqual(scroll.contentInsets.bottom, 0, accuracy: 1)
    }

    func testAnInsetThatIsNoDistanceCountsAsNone() {
        XCTAssertNil(AIConversation.covered(nil))
        XCTAssertEqual(AIConversation.covered(-4), 0)
        XCTAssertEqual(AIConversation.covered(.nan), 0)
        XCTAssertEqual(AIConversation.covered(.infinity), 0)
        XCTAssertEqual(AIConversation.covered(72), 72)
    }
}
#endif
