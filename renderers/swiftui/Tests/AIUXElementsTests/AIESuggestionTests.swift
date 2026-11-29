import SwiftUI
import Testing
@testable import AIUXElements

@Suite struct AIESuggestionTests {
    private let expectedCounts: [String: Int] = [
        "default": 4,
        "labels only": 3,
        "none": 0,
    ]

    private func fixture(_ name: String) throws -> AIESuggestionData {
        try AIEFixtures.data("suggestion", name, of: AIESuggestionData.self)
    }

    @Test func everyFixtureCaseHasAnExpectation() throws {
        let names = try AIEFixtures.cases("suggestion", of: AIESuggestionData.self).map(\.name)
        #expect(names.sorted() == expectedCounts.keys.sorted())
    }

    @Test func drawsEveryFixtureSuggestionInOrder() throws {
        for testCase in try AIEFixtures.cases("suggestion", of: AIESuggestionData.self) {
            let want = try #require(expectedCounts[testCase.name])
            let got = AIESuggestionPresentation(data: testCase.data)
            #expect(got.suggestions.count == want, "\(testCase.name)")
            #expect(got.suggestions == testCase.data.suggestions, "\(testCase.name)")
        }
    }

    @Test func pressSendsThePrompt() throws {
        let item = try #require(try fixture("default").suggestions.first)
        #expect(AIESuggestionPresentation.event(for: item) == AIEEvent("aiux.suggestion.select", [
            "suggestionId": .string("sg1"),
            "prompt": .string("Explain the error in the last test run and suggest a fix."),
        ]))
    }

    @Test func pressWithoutPromptSendsTheLabel() throws {
        let item = try #require(try fixture("labels only").suggestions.first)
        #expect(AIESuggestionPresentation.event(for: item).payload == [
            "suggestionId": .string("sg1"),
            "prompt": .string("Résumer la PR 42"),
        ])
    }

    @Test func emptyPromptIsStillAPrompt() {
        let item = AIESuggestionItemData(id: "e", label: "Label", prompt: "")
        #expect(AIESuggestionPresentation.event(for: item).payload["prompt"] == .string(""))
    }

    @MainActor
    @Test func everyFixtureCaseRenders() throws {
        for testCase in try AIEFixtures.cases("suggestion", of: AIESuggestionData.self) {
            let renderer = ImageRenderer(content: AIESuggestionView(data: testCase.data).frame(width: 360))
            // An empty case draws nothing, so only non-empty cases must produce an image.
            if testCase.data.suggestions.isEmpty { continue }
            let image = try #require(renderer.cgImage, "\(testCase.name)")
            #expect(image.height >= 16, "\(testCase.name)")
        }
    }
}
