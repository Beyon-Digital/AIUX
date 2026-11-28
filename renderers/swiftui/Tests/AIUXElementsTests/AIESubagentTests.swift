import SwiftUI
import Testing
@testable import AIUXElements

@Suite struct AIESubagentTests {
    private struct Expected {
        let title: String
        var status = AIETraceStatus.done
        var description: String?
    }

    private let expected: [String: Expected] = [
        "running": Expected(title: "Running the researcher agent", status: .running),
        "complete": Expected(title: "Ran the reviewer agent", description: "1m 5s"),
        "failed": Expected(title: "Failed to run the migrator agent", status: .error, description: "5s"),
    ]

    private func fixture(_ name: String) throws -> AIESubagentData {
        try AIEFixtures.data("subagent", name, of: AIESubagentData.self)
    }

    // MARK: - Presentation

    @Test func everyFixtureCaseHasAnExpectation() throws {
        let names = try AIEFixtures.cases("subagent", of: AIESubagentData.self).map(\.name)
        #expect(names.sorted() == expected.keys.sorted())
    }

    @Test func describesEveryFixtureCase() throws {
        for testCase in try AIEFixtures.cases("subagent", of: AIESubagentData.self) {
            let want = try #require(expected[testCase.name])
            let got = AIESubagentPresentation(data: testCase.data)
            #expect(got.title == want.title, "\(testCase.name)")
            #expect(got.status == want.status, "\(testCase.name)")
            #expect(got.description == want.description, "\(testCase.name)")
            #expect(!got.autoOpen, "\(testCase.name)")
        }
    }

    @Test(arguments: [
        (0, "0s"),
        (499, "0s"),
        (4800, "5s"),
        (59_499, "59s"),
        (60_000, "1m 0s"),
        (65_000, "1m 5s"),
    ])
    func durationReadsLikeTheWebTwin(ms: Int, text: String) {
        #expect(AIESubagentPresentation.duration(ms) == text)
    }

    @Test func noDurationMeansNoDescription() {
        let data = AIESubagentData(name: "x", status: .running)
        #expect(AIESubagentPresentation(data: data).description == nil)
    }

    @Test func openWhenTheDataSaysSo() throws {
        var data = try fixture("complete")
        data.defaultOpen = true
        #expect(AIESubagentPresentation(data: data).autoOpen)
    }

    // MARK: - Rendering

    @MainActor
    @Test func everyFixtureCaseRenders() throws {
        for testCase in try AIEFixtures.cases("subagent", of: AIESubagentData.self) {
            let renderer = ImageRenderer(content: AIESubagentView(data: testCase.data).frame(width: 360))
            let image = try #require(renderer.cgImage, "\(testCase.name)")
            #expect(image.height >= 16, "\(testCase.name)")
        }
    }

    #if os(macOS)
    @MainActor
    @Test func detailTakesNoSpaceUntilOpen() throws {
        func height(_ data: AIESubagentData) -> CGFloat {
            NSHostingView(rootView: AIESubagentView(data: data).frame(width: 360)).fittingSize.height
        }
        var data = try fixture("complete")
        data.defaultOpen = false
        let closed = height(data)
        data.defaultOpen = true
        #expect(height(data) > closed)
    }
    #endif
}
