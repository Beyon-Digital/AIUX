import SwiftUI
import Testing
@testable import AIUXElements

@Suite struct AIEChainOfThoughtTests {
    private struct Expected {
        let title: String
        var running = false
    }

    private let expected: [String: Expected] = [
        "running": Expected(title: "Researching", running: true),
        "done": Expected(title: "Researched in 3 steps"),
        "error": Expected(title: "Researched in 2 steps"),
        "unicode": Expected(title: "Researching", running: true),
    ]

    private func fixture(_ name: String) throws -> AIEChainOfThoughtData {
        try AIEFixtures.data("chain-of-thought", name, of: AIEChainOfThoughtData.self)
    }

    // MARK: - Presentation

    @Test func everyFixtureCaseHasAnExpectation() throws {
        let names = try AIEFixtures.cases("chain-of-thought", of: AIEChainOfThoughtData.self).map(\.name)
        #expect(names.sorted() == expected.keys.sorted())
    }

    @Test func describesEveryFixtureCase() throws {
        for testCase in try AIEFixtures.cases("chain-of-thought", of: AIEChainOfThoughtData.self) {
            let want = try #require(expected[testCase.name])
            let got = AIEChainOfThoughtPresentation(data: testCase.data)
            #expect(got.title == want.title, "\(testCase.name)")
            #expect(got.running == want.running, "\(testCase.name)")
            #expect(got.status == (want.running ? .running : .done), "\(testCase.name)")
        }
    }

    @Test func opensWhileRunningUnlessDataSaysOtherwise() throws {
        #expect(AIEChainOfThoughtPresentation(data: try fixture("running")).automaticallyOpen)
        #expect(!AIEChainOfThoughtPresentation(data: try fixture("done")).automaticallyOpen)
        #expect(AIEChainOfThoughtPresentation(data: try fixture("error")).automaticallyOpen)
    }

    @Test func singleStepIsSingular() {
        let data = AIEChainOfThoughtData(steps: [AIEChainOfThoughtStepData(id: "a", title: "Read")])
        #expect(AIEChainOfThoughtPresentation(data: data).title == "Researched in 1 step")
    }

    @Test func titleOverridesTheDerivedOne() throws {
        var data = try fixture("done")
        data.title = "Looked into it"
        #expect(AIEChainOfThoughtPresentation(data: data).title == "Looked into it")
    }

    @Test func stepStatusMapsToTraceStatusAndIcon() {
        #expect(AIEChainOfThoughtPresentation.traceStatus(for: .complete) == .done)
        #expect(AIEChainOfThoughtPresentation.traceStatus(for: .running) == .running)
        #expect(AIEChainOfThoughtPresentation.traceStatus(for: .error) == .error)
        #expect(AIEChainOfThoughtPresentation.traceStatus(for: .pending) == .pending)

        #expect(AIEChainOfThoughtPresentation.icon(for: .complete) == .circleCheck)
        #expect(AIEChainOfThoughtPresentation.icon(for: .running) == .circleDot)
        #expect(AIEChainOfThoughtPresentation.icon(for: .error) == .circleX)
        #expect(AIEChainOfThoughtPresentation.icon(for: .pending) == .circle)
    }

    // MARK: - Rendering

    @MainActor
    @Test func everyFixtureCaseRenders() throws {
        for testCase in try AIEFixtures.cases("chain-of-thought", of: AIEChainOfThoughtData.self) {
            let renderer = ImageRenderer(content: AIEChainOfThoughtView(data: testCase.data).frame(width: 360))
            let image = try #require(renderer.cgImage, "\(testCase.name)")
            #expect(image.height >= 16, "\(testCase.name)")
        }
    }
}
