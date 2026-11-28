import SwiftUI
import Testing
@testable import AIUXElements

@Suite struct AIEMessageTests {
    private struct Expected {
        var align = AIEAlign.start
        var variant = AIEBubbleVariant.ghost
        var actions: [AIEMessageAction] = []
        var showsBubble = true
    }

    private let expected: [String: Expected] = [
        "assistant streaming": Expected(),
        "user with attachments": Expected(align: .end, variant: .muted, actions: [.edit, .copy]),
        "system error": Expected(actions: [.retry], showsBubble: false),
        "assistant done": Expected(actions: [.copy, .retry, .good, .bad]),
    ]

    private func cases() throws -> [AIEFixtureCase<AIEMessageData>] {
        try AIEFixtures.cases("message", of: AIEMessageData.self)
    }

    @Test func everyFixtureCaseHasAnExpectation() throws {
        #expect(try cases().map(\.name).sorted() == expected.keys.sorted())
    }

    @Test func describesEveryFixtureCase() throws {
        for testCase in try cases() {
            let want = try #require(expected[testCase.name])
            let got = AIEMessagePresentation(data: testCase.data)
            #expect(got.align == want.align, "\(testCase.name)")
            #expect(got.variant == want.variant, "\(testCase.name)")
            #expect(got.actions == want.actions, "\(testCase.name)")
            #expect(got.showsBubble == want.showsBubble, "\(testCase.name)")
        }
    }

    @Test func repeatedActionsAppearOnce() {
        let data = AIEMessageData(id: "m", role: .assistant, text: "", streaming: true,
                                  actions: [.copy, .edit, .copy])
        let got = AIEMessagePresentation(data: data)
        #expect(got.actions == [.copy, .edit])
        #expect(got.showsBubble)
    }

    @Test(arguments: [
        (AIEMessageAction.copy, "aiux.message.copy"),
        (.retry, "aiux.message.retry"),
        (.edit, "aiux.message.edit"),
    ])
    func actionsEmitTheMessage(action: AIEMessageAction, name: String) {
        #expect(AIEMessagePresentation.event(for: action, messageID: "m4")
            == AIEEvent(name, ["messageId": .string("m4")]))
    }

    @Test(arguments: [AIEMessageAction.good, .bad])
    func feedbackCarriesItsValue(action: AIEMessageAction) {
        #expect(AIEMessagePresentation.event(for: action, messageID: "m4") == AIEEvent("aiux.message.feedback", [
            "messageId": .string("m4"),
            "value": .string(action.rawValue),
        ]))
    }

    @Test func onlyMatchingFeedbackIsSelected() {
        #expect(AIEMessagePresentation.isSelected(.good, feedback: .good))
        #expect(!AIEMessagePresentation.isSelected(.bad, feedback: .good))
        #expect(!AIEMessagePresentation.isSelected(.good, feedback: nil))
        #expect(!AIEMessagePresentation.isSelected(.copy, feedback: .good))
    }

    @Test func errorAndLinkEvents() throws {
        #expect(AIEMessagePresentation.errorRetryEvent(messageID: "m3")
            == AIEEvent("aiux.error.retry", ["messageId": .string("m3")]))
        let page = try #require(URL(string: "https://example.dev/a"))
        #expect(AIEMessagePresentation.linkEvent(page)
            == AIEEvent("aiux.link.open", ["url": .string("https://example.dev/a")]))
        let cite = try #require(URL(string: "aiux-cite:s1"))
        #expect(AIEMessagePresentation.linkEvent(cite) == nil)
    }

    @Test func everyPressRestartsTheCopiedCheck() {
        var state = AIEMessageCopyState()
        state.copy()
        state.copy()
        #expect(state.isCopied)
        #expect(state.presses == 2)
        state.expire()
        #expect(!state.isCopied)
    }

    @MainActor
    @Test func avatarShowsTheFirstLetter() {
        #expect(AIEMessageAvatar.initial(of: " jai") == "J")
        #expect(AIEMessageAvatar.initial(of: nil) == "")
    }

    @MainActor
    @Test func everyFixtureCaseRenders() throws {
        for testCase in try cases() {
            let renderer = ImageRenderer(content: AIEMessageView(data: testCase.data).frame(width: 360))
            let image = try #require(renderer.cgImage, "\(testCase.name)")
            #expect(image.height >= 16, "\(testCase.name)")
        }
    }

    @MainActor
    @Test func citationsRender() throws {
        let data = AIEMessageData(id: "m", role: .assistant, text: "Limits apply [1](aiux-cite:s1).")
        let sources = [AIESourceData(id: "s1", url: "https://example.dev/limits")]
        let renderer = ImageRenderer(content: AIEMessageView(data: data, sources: sources).frame(width: 360))
        #expect(renderer.cgImage != nil)
    }
}
