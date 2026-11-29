import SwiftUI
import Testing
@testable import AIUXElements

@Suite struct AIEModelSelectorTests {
    private struct Expected {
        let title: String
        let providers: [String?]
        let effortTitle: String?
    }

    private let expected: [String: Expected] = [
        "default": Expected(title: "Fast", providers: ["Acme AI", "On device"], effortTitle: "Medium"),
        "no effort": Expected(title: "Deep", providers: ["Acme AI"], effortTitle: nil),
        "unicode": Expected(title: "Modèle compact 小型", providers: ["Équipe ML"], effortTitle: "Faible 低"),
    ]

    private func cases() throws -> [AIEFixtureCase<AIEModelSelectorData>] {
        try AIEFixtures.cases("model-selector", of: AIEModelSelectorData.self)
    }

    @Test func everyFixtureCaseHasAnExpectation() throws {
        #expect(try cases().map(\.name).sorted() == expected.keys.sorted())
    }

    @Test func describesEveryFixtureCase() throws {
        for testCase in try cases() {
            let want = try #require(expected[testCase.name])
            let got = AIEModelSelectorPresentation(data: testCase.data)
            #expect(got.title == want.title, "\(testCase.name)")
            #expect(got.groups.map(\.label) == want.providers, "\(testCase.name)")
            #expect(got.effortTitle == want.effortTitle, "\(testCase.name)")
            #expect(got.effortGroups.isEmpty == (want.effortTitle == nil), "\(testCase.name)")
            let checked = got.groups.flatMap(\.items).filter { $0.selected == true }.map(\.id)
            #expect(checked == [testCase.data.selectedModelId], "\(testCase.name)")
        }
    }

    @Test func groupsKeepFirstAppearanceOrder() {
        let got = AIEModelSelectorPresentation(data: AIEModelSelectorData(models: [
            AIEModelOptionData(id: "a", name: "A", provider: "One"),
            AIEModelOptionData(id: "b", name: "B"),
            AIEModelOptionData(id: "c", name: "C", provider: "One"),
        ], selectedModelId: "gone", efforts: [AIEEffortOptionData(id: "low", label: "Low")]))
        #expect(got.groups.map(\.label) == ["One", nil])
        #expect(got.groups.map { $0.items.map(\.id) } == [["a", "c"], ["b"]])
        #expect(got.title == "Select model")
        #expect(got.effortTitle == "Select effort")
    }

    @Test func selectionsEmitExactEvents() {
        #expect(AIEModelSelectorPresentation.modelEvent("deep-1")
            == AIEEvent("aiux.model.select", ["modelId": .string("deep-1")]))
        #expect(AIEModelSelectorPresentation.effortEvent("high")
            == AIEEvent("aiux.effort.select", ["effortId": .string("high")]))
    }

    @MainActor
    @Test func everyFixtureCaseRenders() throws {
        for testCase in try cases() {
            let renderer = ImageRenderer(content: AIEModelSelectorView(data: testCase.data).frame(width: 360))
            let image = try #require(renderer.cgImage, "\(testCase.name)")
            #expect(image.height >= 16, "\(testCase.name)")
        }
    }
}
