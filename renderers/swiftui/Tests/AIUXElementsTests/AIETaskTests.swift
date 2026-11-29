import SwiftUI
import Testing
@testable import AIUXElements

@Suite struct AIETaskTests {
    private struct Expected {
        let title: String
        var status = AIETraceStatus.done
        var autoOpen = false
    }

    private let expected: [String: Expected] = [
        "running": Expected(title: "Investigating flaky checkout tests", status: .running, autoOpen: true),
        "complete": Expected(title: "Updated the lint config"),
        "error": Expected(title: "Migrating the settings page", status: .error, autoOpen: true),
        "unicode": Expected(title: "Mise à jour des traductions 翻译更新", status: .pending, autoOpen: true),
    ]

    private func fixture(_ name: String) throws -> AIETaskData {
        try AIEFixtures.data("task", name, of: AIETaskData.self)
    }

    // MARK: - Presentation

    @Test func everyFixtureCaseHasAnExpectation() throws {
        let names = try AIEFixtures.cases("task", of: AIETaskData.self).map(\.name)
        #expect(names.sorted() == expected.keys.sorted())
    }

    @Test func describesEveryFixtureCase() throws {
        for testCase in try AIEFixtures.cases("task", of: AIETaskData.self) {
            let want = try #require(expected[testCase.name])
            let got = AIETaskPresentation(data: testCase.data)
            #expect(got.title == want.title, "\(testCase.name)")
            #expect(got.status == want.status, "\(testCase.name)")
            #expect(got.autoOpen == want.autoOpen, "\(testCase.name)")
        }
    }

    @Test func reportedOpenStateWins() throws {
        var data = try fixture("running")
        data.defaultOpen = false
        #expect(!AIETaskPresentation(data: data).autoOpen)
    }

    @Test(arguments: [
        (AIEStepStatus.complete, AIETraceStatus.done),
        (.running, .running),
        (.error, .error),
        (.pending, .pending),
    ])
    func lineStatusFollowsData(status: AIEStepStatus, traceStatus: AIETraceStatus) {
        let data = AIETaskData(title: "x", status: status)
        #expect(AIETaskPresentation(data: data).status == traceStatus)
    }

    @Test(arguments: [
        (AIETaskIcon.noIcon, nil),
        (.search, AIEIconName.search),
        (.file, .fileText),
    ])
    func itemIconFollowsData(icon: AIETaskIcon, expectedIcon: AIEIconName?) {
        #expect(AIETaskItemPresentation(status: .complete, icon: icon).icon == expectedIcon)
    }

    @Test func itemsCarryTheirFilesInOrder() throws {
        let items = try fixture("running").items
        let files = items.compactMap(\.files)
        #expect(files == [["src/checkout/clock.ts"], ["src/checkout/cart.test.ts", "src/checkout/expiry.ts"]])
    }

    // MARK: - Rendering

    @MainActor
    @Test func everyFixtureCaseRenders() throws {
        for testCase in try AIEFixtures.cases("task", of: AIETaskData.self) {
            let renderer = ImageRenderer(content: AIETaskView(data: testCase.data).frame(width: 360))
            let image = try #require(renderer.cgImage, "\(testCase.name)")
            #expect(image.height >= 16, "\(testCase.name)")
        }
    }
}
