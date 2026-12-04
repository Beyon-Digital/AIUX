#if os(macOS)
import AppKit
import SwiftUI
import XCTest
@testable import AIUXSwiftUI
import AIUXElements

/// The composer settings a host controls, checked on the hosted view.
@MainActor
final class AIConversationComposerTests: XCTestCase {
    private func store(_ id: String) -> AIUXSessionStore {
        let backend = AIUXSessionStoreTests.FakeBackend()
        backend.snapshotJson = #"{"sessionId":"\#(id)","messages":[]}"#
        return AIUXSessionStore(backend: backend)
    }

    private func host(_ view: AIConversation) -> NSHostingView<AIConversation> {
        let hosting = NSHostingView(rootView: view)
        hosting.frame = NSRect(x: 0, y: 0, width: 420, height: 640)
        let window = NSWindow(contentRect: hosting.frame, styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = hosting
        addTeardownBlock { @MainActor in window.contentView = nil }
        settle(hosting)
        return hosting
    }

    private func settle(_ view: NSView) {
        view.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.15))
        view.layoutSubtreeIfNeeded()
    }

    private func field(in view: NSView) -> NSTextView? {
        if let text = view as? NSTextView, text.isEditable { return text }
        for child in view.subviews {
            if let found = field(in: child) { return found }
        }
        return nil
    }

    func testShowsTheHostsPlaceholderAndStartingDraft() throws {
        let hosting = host(AIConversation(store: store("a"), composerPlaceholder: "Ask anything", defaultDraft: "Half a"))
        let text = try XCTUnwrap(field(in: hosting))
        XCTAssertEqual(text.accessibilityLabel(), "Ask anything")
        XCTAssertEqual(text.string, "Half a")
    }

    func testAStartingDraftIsReadOnceAndBelongsToItsSession() throws {
        let first = store("a")
        let hosting = host(AIConversation(store: first, defaultDraft: "Half a"))
        let text = try XCTUnwrap(field(in: hosting))
        text.insertText(" thought", replacementRange: NSRange(location: 6, length: 0))
        settle(hosting)
        // A host that stores drafts passes an older value back; typing must survive.
        hosting.rootView = AIConversation(store: first, defaultDraft: "Half a th")
        settle(hosting)
        XCTAssertEqual(try XCTUnwrap(field(in: hosting)).string, "Half a thought")

        hosting.rootView = AIConversation(store: store("b"), defaultDraft: "saved for b")
        settle(hosting)
        XCTAssertEqual(try XCTUnwrap(field(in: hosting)).string, "saved for b")
    }

    func testTheComposerUsesTheThemesFont() throws {
        var theme = AIUXTheme.default
        theme.fonts = AIEFonts(sans: AIEFontFamily("Courier"))
        let hosting = NSHostingView(rootView: AIConversation(store: store("a"), defaultDraft: "x").aiuxTheme(theme))
        hosting.frame = NSRect(x: 0, y: 0, width: 420, height: 640)
        let window = NSWindow(contentRect: hosting.frame, styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = hosting
        addTeardownBlock { @MainActor in window.contentView = nil }
        settle(hosting)
        XCTAssertEqual(try XCTUnwrap(field(in: hosting)).font?.familyName, "Courier")
    }

    func testAnotherSessionDoesNotInheritTheDraft() throws {
        let hosting = host(AIConversation(store: store("a")))
        let first = try XCTUnwrap(field(in: hosting))
        first.insertText("only for a", replacementRange: NSRange(location: 0, length: 0))
        settle(hosting)
        XCTAssertEqual(first.string, "only for a")

        hosting.rootView = AIConversation(store: store("b"))
        settle(hosting)
        XCTAssertEqual(try XCTUnwrap(field(in: hosting)).string, "")
    }
}
#endif
