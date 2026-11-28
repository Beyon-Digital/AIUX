import Foundation
import SwiftUI
import Testing
@testable import AIUXElements

@Suite struct AIEReasoningTests {
    private struct Expected {
        let title: String
        var streaming = false
        var hasText = true
        var automaticallyOpen = false
    }

    private let expected: [String: Expected] = [
        "streaming with text": Expected(title: "Thinking", streaming: true, automaticallyOpen: true),
        "done": Expected(title: "Thought for 7s"),
        "short": Expected(title: "Thought for 1s"),
        "no text yet": Expected(title: "Thinking", streaming: true, hasText: false, automaticallyOpen: true),
    ]

    private func fixture(_ name: String) throws -> AIEReasoningData {
        try AIEFixtures.data("reasoning", name, of: AIEReasoningData.self)
    }

    // MARK: - Presentation

    @Test func everyFixtureCaseHasAnExpectation() throws {
        let names = try AIEFixtures.cases("reasoning", of: AIEReasoningData.self).map(\.name)
        #expect(names.sorted() == expected.keys.sorted())
    }

    @Test func describesEveryFixtureCase() throws {
        for testCase in try AIEFixtures.cases("reasoning", of: AIEReasoningData.self) {
            let want = try #require(expected[testCase.name])
            let got = AIEReasoningPresentation(data: testCase.data)
            #expect(got.title == want.title, "\(testCase.name)")
            #expect(got.streaming == want.streaming, "\(testCase.name)")
            #expect(got.hasText == want.hasText, "\(testCase.name)")
            #expect(got.automaticallyOpen == want.automaticallyOpen, "\(testCase.name)")
            #expect(got.status == (want.streaming ? .running : .done), "\(testCase.name)")
        }
    }

    @Test func durationRoundsToWholeSecondsWithAFloorOfOne() {
        #expect(AIEReasoningPresentation(data: AIEReasoningData(text: "x", durationMs: 2500)).title == "Thought for 3s")
        #expect(AIEReasoningPresentation(data: AIEReasoningData(text: "x", durationMs: 0)).title == "Thought for 1s")
    }

    @Test func doneWithoutDurationIsPlainThought() {
        #expect(AIEReasoningPresentation(data: AIEReasoningData(text: "x", streaming: false)).title == "Thought")
    }

    @Test func blankTextCountsAsNoText() {
        let got = AIEReasoningPresentation(data: AIEReasoningData(text: " \n ", streaming: false))
        #expect(!got.hasText)
        #expect(!got.isVisible)
    }

    @Test func defaultOpenOverridesTheClosedDefaultWhenDone() throws {
        var data = try fixture("done")
        data.defaultOpen = true
        #expect(AIEReasoningPresentation(data: data).automaticallyOpen)
    }

    @Test func linkTapEmitsLinkOpen() throws {
        let url = try #require(URL(string: "https://docs.example-runtime.dev/guides/caching"))
        #expect(AIEReasoningPresentation.linkEvent(url) == AIEEvent("aiux.link.open", [
            "url": .string("https://docs.example-runtime.dev/guides/caching"),
        ]))
    }

    // MARK: - Rendering

    @MainActor
    @Test func everyFixtureCaseRenders() throws {
        for testCase in try AIEFixtures.cases("reasoning", of: AIEReasoningData.self) {
            let renderer = ImageRenderer(content: AIEReasoningView(data: testCase.data).frame(width: 360))
            let image = try #require(renderer.cgImage, "\(testCase.name)")
            #expect(image.height >= 16, "\(testCase.name)")
        }
    }
}
