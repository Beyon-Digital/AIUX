import SwiftUI
import Testing
@testable import AIUXElements

@Suite struct AIEContextTests {
    private struct Expected {
        let title: String
        let used: String
        let max: String
        let rows: [AIEContextPresentation.Row]
    }

    private func row(_ label: String, _ value: String) -> AIEContextPresentation.Row {
        AIEContextPresentation.Row(label: label, value: value)
    }

    private let expected: [String: Expected] = [
        "default": Expected(title: "6% context", used: "12.3K", max: "200K", rows: [
            AIEContextPresentation.Row(label: "Input", value: "9.8K"),
            AIEContextPresentation.Row(label: "Output", value: "2.1K"),
            AIEContextPresentation.Row(label: "Reasoning", value: "400"),
            AIEContextPresentation.Row(label: "Cached", value: "6.5K"),
            AIEContextPresentation.Row(label: "Cost", value: "$0.0421"),
        ]),
        "near limit": Expected(title: "92% context", used: "183.5K", max: "200K", rows: [
            AIEContextPresentation.Row(label: "Input", value: "170.2K"),
            AIEContextPresentation.Row(label: "Output", value: "13.3K"),
        ]),
        "empty": Expected(title: "0% context", used: "0", max: "200K", rows: []),
        "no cost": Expected(title: "13% context", used: "4.1K", max: "32K", rows: [
            AIEContextPresentation.Row(label: "Input", value: "3.9K"),
            AIEContextPresentation.Row(label: "Output", value: "196"),
        ]),
    ]

    @Test func everyFixtureCaseHasAnExpectation() throws {
        let names = try AIEFixtures.cases("context", of: AIEContextData.self).map(\.name)
        #expect(names.sorted() == expected.keys.sorted())
    }

    @Test func describesEveryFixtureCase() throws {
        for testCase in try AIEFixtures.cases("context", of: AIEContextData.self) {
            let want = try #require(expected[testCase.name])
            let got = AIEContextPresentation(data: testCase.data)
            #expect(got.title == want.title, "\(testCase.name)")
            #expect(got.usedText == want.used, "\(testCase.name)")
            #expect(got.maxText == want.max, "\(testCase.name)")
            #expect(got.rows == want.rows, "\(testCase.name)")
        }
    }

    @Test func percentIsClampedToZeroHundred() {
        #expect(AIEContextPresentation(data: AIEContextData(usedTokens: 300, maxTokens: 200)).percent == 100)
        #expect(AIEContextPresentation(data: AIEContextData(usedTokens: 5, maxTokens: 0)).percent == 0)
    }

    @Test func percentRoundsToTheNearestWhole() {
        #expect(AIEContextPresentation(data: AIEContextData(usedTokens: 1, maxTokens: 200)).percent == 1)
        #expect(AIEContextPresentation(data: AIEContextData(usedTokens: 1, maxTokens: 400)).percent == 0)
        #expect(AIEContextPresentation(data: AIEContextData(usedTokens: 3, maxTokens: 400)).percent == 1)
    }

    @Test func zeroCountsAreStillRows() {
        let data = AIEContextData(usedTokens: 0, maxTokens: 10, inputTokens: 0, costUsd: 0)
        let got = AIEContextPresentation(data: data)
        #expect(got.rows == [row("Input", "0"), row("Cost", "$0.00")])
    }

    @Test func absentCountsHaveNoRow() {
        let got = AIEContextPresentation(data: AIEContextData(usedTokens: 1, maxTokens: 10))
        #expect(got.rows.isEmpty)
    }

    @MainActor
    @Test func everyFixtureCaseRenders() throws {
        for testCase in try AIEFixtures.cases("context", of: AIEContextData.self) {
            let renderer = ImageRenderer(content: AIEContextView(data: testCase.data).frame(width: 360))
            let image = try #require(renderer.cgImage, "\(testCase.name)")
            #expect(image.height >= 16, "\(testCase.name)")
        }
    }
}
