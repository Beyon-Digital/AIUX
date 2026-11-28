import SwiftUI
import Testing
@testable import AIUXElements

@Suite struct AIEQueueTests {
    private struct Expected {
        let todoTitle: String?
        let completedTitle: String?
    }

    private let expected: [String: Expected] = [
        "mixed and streaming": Expected(todoTitle: "3 to do", completedTitle: "1 completed"),
        "completed only": Expected(todoTitle: nil, completedTitle: "2 completed"),
        "empty": Expected(todoTitle: nil, completedTitle: nil),
        "unicode": Expected(todoTitle: "2 to do", completedTitle: nil),
    ]

    private func fixture(_ name: String) throws -> AIEQueueData {
        try AIEFixtures.data("queue", name, of: AIEQueueData.self)
    }

    // MARK: - Presentation

    @Test func everyFixtureCaseHasAnExpectation() throws {
        let names = try AIEFixtures.cases("queue", of: AIEQueueData.self).map(\.name)
        #expect(names.sorted() == expected.keys.sorted())
    }

    @Test func describesEveryFixtureCase() throws {
        for testCase in try AIEFixtures.cases("queue", of: AIEQueueData.self) {
            let want = try #require(expected[testCase.name])
            let got = AIEQueuePresentation(data: testCase.data)
            #expect(got.todoTitle == want.todoTitle, "\(testCase.name)")
            #expect(got.completedTitle == want.completedTitle, "\(testCase.name)")
        }
    }

    @Test func inProgressRunsOnlyWhileStreaming() {
        let streaming = AIEQueueItemPresentation(status: .inProgress, streaming: true)
        #expect(streaming.status == .running)
        #expect(streaming.icon == .circleDot)

        let settled = AIEQueueItemPresentation(status: .inProgress, streaming: false)
        #expect(settled.status == .done)
        #expect(settled.icon == .circleDot)
    }

    @Test(arguments: [
        (AIEQueueStatus.pending, AIEIconName.circle),
        (.completed, .circleCheck),
    ])
    func idleItemIcons(status: AIEQueueStatus, icon: AIEIconName) {
        let got = AIEQueueItemPresentation(status: status, streaming: true)
        #expect(got.icon == icon)
        #expect(got.status == .done)
    }

    @Test func keepsItemOrderWithinEachSection() throws {
        let got = AIEQueuePresentation(data: try fixture("mixed and streaming"))
        #expect(got.todo.map(\.id) == ["q2", "q3", "q4"])
        #expect(got.completed.map(\.id) == ["q1"])
    }

    // MARK: - Rendering

    @MainActor
    @Test func everyFixtureCaseRenders() throws {
        for testCase in try AIEFixtures.cases("queue", of: AIEQueueData.self) {
            // An empty queue draws nothing, so it has no image to check.
            guard !testCase.data.items.isEmpty else { continue }
            let renderer = ImageRenderer(content: AIEQueueView(data: testCase.data).frame(width: 360))
            let image = try #require(renderer.cgImage, "\(testCase.name)")
            #expect(image.height >= 16, "\(testCase.name)")
        }
    }
}
