import SwiftUI
import Testing
@testable import AIUXElements

@Suite struct AIEPromptInputTests {
    private struct Expected {
        var placeholder = "Send a message"
        var submit = AIEPromptInputSubmit.send
        var canSend = false
    }

    private let expected: [String: Expected] = [
        "empty": Expected(),
        "draft with attachment": Expected(canSend: true),
        "submitted": Expected(submit: .sending),
        "streaming": Expected(submit: .stop),
        "disabled": Expected(placeholder: "Sign in to send messages"),
    ]

    private func cases() throws -> [AIEFixtureCase<AIEPromptInputData>] {
        try AIEFixtures.cases("prompt-input", of: AIEPromptInputData.self)
    }

    @Test func everyFixtureCaseHasAnExpectation() throws {
        #expect(try cases().map(\.name).sorted() == expected.keys.sorted())
    }

    @Test func describesEveryFixtureCase() throws {
        for testCase in try cases() {
            let want = try #require(expected[testCase.name])
            let got = AIEPromptInputPresentation(data: testCase.data)
            #expect(got.placeholder == want.placeholder, "\(testCase.name)")
            #expect(got.submit == want.submit, "\(testCase.name)")
            let draft = AIEPromptInputState(value: testCase.data.value)
            #expect(draft.canSend(testCase.data) == want.canSend, "\(testCase.name)")
        }
    }

    @Test func errorStatusCanSendAgain() {
        #expect(AIEPromptInputPresentation(data: AIEPromptInputData(status: .error)).submit == .send)
    }

    @Test func sendingEmitsOnceAndClearsTheDraft() {
        let data = AIEPromptInputData(
            attachments: [AIEAttachmentData(id: "a1", name: "a.sql")],
            modelSelector: AIEModelSelectorData(selectedModelId: "fast-1", selectedEffortId: "low")
        )
        var draft = AIEPromptInputState(value: "  Add pagination\n")
        #expect(draft.send(data) == AIEEvent("aiux.composer.send", [
            "text": .string("Add pagination"),
            "attachmentIds": .array([.string("a1")]),
            "modelId": .string("fast-1"),
            "effortId": .string("low"),
        ]))
        #expect(draft.text.isEmpty)
        #expect(draft.sentCount == 1)
    }

    @Test func blankDraftWithoutAttachmentsIsNotSent() {
        var draft = AIEPromptInputState(value: " \n ")
        #expect(draft.send(AIEPromptInputData()) == nil)
        #expect(draft.text == " \n ")
        #expect(draft.sentCount == 0)
    }

    @Test func attachmentsAloneCanBeSent() {
        var draft = AIEPromptInputState()
        let data = AIEPromptInputData(attachments: [AIEAttachmentData(id: "a1", name: "a")])
        #expect(draft.send(data) == AIEEvent("aiux.composer.send", [
            "text": .string(""),
            "attachmentIds": .array([.string("a1")]),
        ]))
    }

    @Test(arguments: [AIEChatStatus.submitted, .streaming])
    func busyComposerKeepsTheDraft(status: AIEChatStatus) {
        var draft = AIEPromptInputState(value: "Next")
        #expect(draft.send(AIEPromptInputData(status: status)) == nil)
        #expect(draft.text == "Next")
    }

    @Test func disabledComposerDoesNotSend() {
        var draft = AIEPromptInputState(value: "Hi")
        #expect(draft.send(AIEPromptInputData(disabled: true)) == nil)
    }

    @Test func editingEmitsOnlyRealChanges() {
        var draft = AIEPromptInputState(value: "a")
        #expect(draft.edit("a") == nil)
        #expect(draft.edit("ab") == AIEEvent("aiux.composer.change", ["text": .string("ab")]))
        #expect(draft.text == "ab")
    }

    @Test func hostValueReplacesTheDraftUnlessRemoved() {
        var draft = AIEPromptInputState(value: "a")
        draft.replace(with: nil)
        #expect(draft.text == "a")
        draft.replace(with: "")
        #expect(draft.text.isEmpty)
    }

    @MainActor
    @Test func everyFixtureCaseRenders() throws {
        for testCase in try cases() {
            let renderer = ImageRenderer(content: AIEPromptInputView(data: testCase.data).frame(width: 360))
            let image = try #require(renderer.cgImage, "\(testCase.name)")
            #expect(image.height >= 44, "\(testCase.name)")
        }
    }
}
