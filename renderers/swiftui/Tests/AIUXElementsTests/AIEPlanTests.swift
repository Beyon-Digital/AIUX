import SwiftUI
import Testing
@testable import AIUXElements

@Suite struct AIEPlanTests {
    private struct Expected {
        let title: String
        let description: String
        var status = AIETraceStatus.done
        var autoOpen = true
    }

    private let expected: [String: Expected] = [
        "streaming": Expected(title: "Plan: Migrate the billing webhooks", description: "1 of 3 done", status: .running),
        "complete": Expected(title: "Plan: Rename the date helpers", description: "3 of 3 done"),
        "error": Expected(title: "Plan: Apply the orders schema change", description: "1 of 3 done"),
        "unicode": Expected(title: "Plan: Mise à jour du schéma 数据库更新", description: "1 of 2 done"),
    ]

    private func fixture(_ name: String) throws -> AIEPlanData {
        try AIEFixtures.data("plan", name, of: AIEPlanData.self)
    }

    // MARK: - Presentation

    @Test func everyFixtureCaseHasAnExpectation() throws {
        let names = try AIEFixtures.cases("plan", of: AIEPlanData.self).map(\.name)
        #expect(names.sorted() == expected.keys.sorted())
    }

    @Test func describesEveryFixtureCase() throws {
        for testCase in try AIEFixtures.cases("plan", of: AIEPlanData.self) {
            let want = try #require(expected[testCase.name])
            let got = AIEPlanPresentation(data: testCase.data)
            #expect(got.title == want.title, "\(testCase.name)")
            #expect(got.description == want.description, "\(testCase.name)")
            #expect(got.status == want.status, "\(testCase.name)")
            #expect(got.autoOpen == want.autoOpen, "\(testCase.name)")
        }
    }

    @Test func closedWhenTheDataSaysSo() throws {
        var data = try fixture("complete")
        data.defaultOpen = false
        #expect(!AIEPlanPresentation(data: data).autoOpen)
    }

    @Test func openByDefaultWithoutDefaultOpen() {
        let data = AIEPlanData(title: "x")
        #expect(AIEPlanPresentation(data: data).autoOpen)
        #expect(AIEPlanPresentation(data: data).status == .done)
    }

    @Test(arguments: [
        (AIEStepStatus.complete, AIEIconName.circleCheck, AIETraceStatus.done),
        (.running, .circleDot, .running),
        (.error, .circleX, .error),
        (.pending, .circle, .pending),
    ])
    func stepPresentation(status: AIEStepStatus, icon: AIEIconName, traceStatus: AIETraceStatus) {
        let got = AIEStepPresentation(status)
        #expect(got.icon == icon)
        #expect(got.status == traceStatus)
    }

    // MARK: - Rendering

    @MainActor
    @Test func everyFixtureCaseRenders() throws {
        for testCase in try AIEFixtures.cases("plan", of: AIEPlanData.self) {
            let renderer = ImageRenderer(content: AIEPlanView(data: testCase.data).frame(width: 360))
            let image = try #require(renderer.cgImage, "\(testCase.name)")
            #expect(image.height >= 16, "\(testCase.name)")
        }
    }

    #if os(macOS)
    @MainActor
    @Test func stepsTakeNoSpaceWhileClosed() throws {
        func height(_ data: AIEPlanData) -> CGFloat {
            NSHostingView(rootView: AIEPlanView(data: data).frame(width: 360)).fittingSize.height
        }
        var data = try fixture("complete")
        data.defaultOpen = false
        let closed = height(data)
        data.defaultOpen = true
        #expect(height(data) > closed)
    }
    #endif
}
