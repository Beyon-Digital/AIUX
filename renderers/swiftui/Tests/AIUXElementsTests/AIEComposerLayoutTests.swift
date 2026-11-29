// The UIKit text area: run on an iOS simulator.
#if canImport(UIKit)
import SwiftUI
import Testing
import UIKit
@testable import AIUXElements

@MainActor
struct AIEComposerLayoutTests {
    private func textArea(_ text: String) async throws -> (AIETextAreaView, UIWindow) {
        let controller = UIHostingController(
            rootView: AIEPromptInput(text: .constant(text), canSend: true, onSend: {}))
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 800))
        window.rootViewController = controller
        window.isHidden = false
        for _ in 0..<100 {
            window.layoutIfNeeded()
            if let area = find(AIETextAreaView.self, in: window), area.textView.frame.height > 0 {
                return (area, window)
            }
            try await Task.sleep(for: .milliseconds(20))
        }
        throw CancellationError()
    }

    private func find<V: UIView>(_ type: V.Type, in view: UIView) -> V? {
        if let match = view as? V { return match }
        return view.subviews.lazy.compactMap { find(type, in: $0) }.first
    }

    @Test func overflowingTextIsCutBetweenLines() async throws {
        let (area, window) = try await textArea((1...9).map { "Line \($0)" }.joined(separator: "\n"))
        defer { window.isHidden = true }
        let textView = area.textView
        let line = try #require(textView.font).lineHeight
        #expect(textView.isScrollEnabled)
        #expect(textView.textContainerInset.top == 0)
        #expect(textView.textContainerInset.bottom == 0)
        // Six whole lines show, and nothing of the seventh in the padding below.
        #expect(abs(textView.frame.height - line * 6) <= 1)
        #expect(textView.frame.minY == AIEInputMetrics.inset)
        #expect(area.bounds.height - textView.frame.maxY == AIEInputMetrics.inset)
        #expect(textView.clipsToBounds)
    }

    @Test func shortTextKeepsItsHeightAndThePaddingFocusesIt() async throws {
        let (area, window) = try await textArea("Hello")
        defer { window.isHidden = true }
        let line = try #require(area.textView.font).lineHeight
        #expect(!area.textView.isScrollEnabled)
        #expect(abs(area.bounds.height - (line + AIEInputMetrics.inset * 2)) <= 1)
        #expect(area.hitTest(CGPoint(x: 40, y: 2), with: nil) === area.textView)
        #expect(area.hitTest(CGPoint(x: 40, y: area.bounds.height - 2), with: nil) === area.textView)
        #expect(area.hitTest(CGPoint(x: 40, y: -2), with: nil) == nil)
    }

    @Test(arguments: [AIEPromptInputSubmit.send, .sending, .stop])
    func theSubmitButtonIsAtLeast44Points(_ submit: AIEPromptInputSubmit) {
        let button = AIEPromptInputSubmitButton(submit: submit, canSend: true, onSend: {}, onStop: {})
        let size = UIHostingController(rootView: button).sizeThatFits(in: CGSize(width: 390, height: 800))
        #expect(size.width >= 44)
        #expect(size.height >= 44)
    }

    @Test func theAttachButtonIsAtLeast44Points() {
        let size = UIHostingController(rootView: AIEPromptInputAttachButton {})
            .sizeThatFits(in: CGSize(width: 390, height: 800))
        #expect(size.width >= 44)
        #expect(size.height >= 44)
    }
}
#endif
