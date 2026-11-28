import SwiftUI
import Testing
@testable import AIUXElements

@Suite struct AIECheckpointTests {
    private let expected: [String: (id: String, label: String)] = [
        "default": ("cp-01", "Before refactoring the auth module"),
        "long label": ("cp-02", "After the first migration run, before rewriting the billing webhook handler and updating the fixtures that depend on it"),
        "unicode": ("cp-03", "Avant la migration du schéma 数据库迁移前"),
    ]

    private func fixture(_ name: String) throws -> AIECheckpointData {
        try AIEFixtures.data("checkpoint", name, of: AIECheckpointData.self)
    }

    @Test func everyFixtureCaseHasAnExpectation() throws {
        let names = try AIEFixtures.cases("checkpoint", of: AIECheckpointData.self).map(\.name)
        #expect(names.sorted() == expected.keys.sorted())
    }

    @Test func describesEveryFixtureCase() throws {
        for testCase in try AIEFixtures.cases("checkpoint", of: AIECheckpointData.self) {
            let want = try #require(expected[testCase.name])
            let got = AIECheckpointPresentation(data: testCase.data)
            #expect(got.id == want.id, "\(testCase.name)")
            #expect(got.label == want.label, "\(testCase.name)")
        }
    }

    @Test func restoreEmitsTheCheckpointID() throws {
        let data = try fixture("default")
        #expect(AIECheckpointPresentation(data: data).restoreEvent == AIEEvent("aiux.checkpoint.restore", [
            "checkpointId": .string("cp-01"),
        ]))
    }

    @Test func restoreKeepsUnicodeIDsIntact() throws {
        let data = AIECheckpointData(id: "cp-ü/3", label: "x")
        #expect(AIECheckpointPresentation(data: data).restoreEvent.payload["checkpointId"] == .string("cp-ü/3"))
    }

    @MainActor
    @Test func everyFixtureCaseRenders() throws {
        for testCase in try AIEFixtures.cases("checkpoint", of: AIECheckpointData.self) {
            let renderer = ImageRenderer(content: AIECheckpointView(data: testCase.data).frame(width: 360))
            let image = try #require(renderer.cgImage, "\(testCase.name)")
            #expect(image.height >= 16, "\(testCase.name)")
        }
    }
}
