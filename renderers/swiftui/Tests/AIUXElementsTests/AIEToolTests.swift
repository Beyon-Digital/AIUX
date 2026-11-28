import SwiftUI
import Testing
@testable import AIUXElements

@Suite struct AIEToolTests {
    private struct Expected {
        let title: String
        var status = AIETraceStatus.done
        var hasResult = false
    }

    private let expected: [String: Expected] = [
        "input streaming": Expected(title: "Running search_files", status: .running),
        "input available": Expected(title: "Running run_tests", status: .running),
        "approval requested": Expected(title: "Delete dist/old.js?"),
        "approval responded": Expected(title: "Running run_shell", status: .running),
        "output available": Expected(title: "Ran read_file", hasResult: true),
        "output error": Expected(title: "Failed to run fetch_url", status: .error, hasResult: true),
        "output denied": Expected(title: "Denied push_branch"),
    ]

    private func fixture(_ name: String) throws -> AIEToolData {
        try AIEFixtures.data("tool", name, of: AIEToolData.self)
    }

    // MARK: - Presentation

    @Test func everyFixtureCaseHasAnExpectation() throws {
        let names = try AIEFixtures.cases("tool", of: AIEToolData.self).map(\.name)
        #expect(names.sorted() == expected.keys.sorted())
    }

    @Test func describesEveryFixtureCase() throws {
        for testCase in try AIEFixtures.cases("tool", of: AIEToolData.self) {
            let want = try #require(expected[testCase.name])
            let got = AIEToolPresentation(data: testCase.data)
            #expect(got.title == want.title, "\(testCase.name)")
            #expect(got.status == want.status, "\(testCase.name)")
            #expect(got.hasResult == want.hasResult, "\(testCase.name)")
        }
    }

    @Test(arguments: ["input streaming", "input available"])
    func pendingCallFailsOnceStreamingStops(name: String) throws {
        var data = try fixture(name)
        data.streaming = false
        let got = AIEToolPresentation(data: data)
        #expect(got.title == "Failed to run \(data.name)")
        #expect(got.status == .error)
    }

    @Test func missingStreamingFlagMeansStillRunning() {
        let got = AIEToolPresentation(data: AIEToolData(id: "a", name: "x", state: .inputAvailable))
        #expect(got.title == "Running x")
        #expect(got.status == .running)
    }

    @Test func titleOverridesTheDerivedOne() throws {
        var data = try fixture("output available")
        data.title = "Read config"
        #expect(AIEToolPresentation(data: data).title == "Read config")
    }

    @Test func approvalTitleFallsBack() {
        var data = AIEToolData(id: "a", name: "x", state: .approvalRequested)
        #expect(AIEToolPresentation(data: data).title == "Run x?")
        data.title = "Custom"
        #expect(AIEToolPresentation(data: data).title == "Custom")
        data.approval = AIEToolApprovalData(id: "ap", title: "Allow x?")
        #expect(AIEToolPresentation(data: data).title == "Allow x?")
    }

    @Test(arguments: [AIEJSONValue.number(0), .bool(false), .string(""), .array([])])
    func falsyOutputIsStillAResult(output: AIEJSONValue) {
        let data = AIEToolData(id: "a", name: "x", state: .outputAvailable, output: output)
        #expect(AIEToolPresentation(data: data).hasResult)
    }

    @Test func nullOutputAndEmptyErrorAreNotResults() {
        let data = AIEToolData(id: "a", name: "x", state: .outputAvailable, output: .null, errorText: "")
        #expect(!AIEToolPresentation(data: data).hasResult)
    }

    @Test func pendingApprovalNamesTheTool() {
        var data = AIEToolData(id: "a", name: "rm", state: .approvalRequested)
        #expect(AIEToolPresentation(data: data).approvalDescription == "Tool: rm")
        data.approval = AIEToolApprovalData(id: "ap", description: "Removes files")
        #expect(AIEToolPresentation(data: data).approvalDescription == "Tool: rm\nRemoves files")
        data.state = .outputAvailable
        #expect(AIEToolPresentation(data: data).approvalDescription == nil)
    }

    #if os(macOS)
    @MainActor
    @Test func pendingApprovalShowsTheInput() {
        func height(_ view: some View) -> CGFloat {
            NSHostingView(rootView: view.frame(width: 360)).fittingSize.height
        }
        let bare = AIEToolData(id: "a", name: "rm", state: .approvalRequested)
        var data = bare
        data.input = .object(["path": .string("dist"), "force": .bool(true)])
        #expect(height(AIEToolView(data: data)) > height(AIEToolView(data: bare)) + 40)

        let plain = AIEConfirmationData(id: "c", title: "Run rm?")
        var detailed = plain
        detailed.input = data.input
        #expect(height(AIEConfirmationView(data: detailed)) > height(AIEConfirmationView(data: plain)) + 40)
    }
    #endif

    // MARK: - Approval

    @Test(arguments: [AIEToolDecision.approved, .rejected])
    func approvalEmitsOnce(decision: AIEToolDecision) {
        var state = AIEToolApprovalState()
        let event = state.resolve("ap-201", decision)
        #expect(event == AIEEvent("aiux.approval.resolve", [
            "approvalId": .string("ap-201"),
            "decision": .string(decision.rawValue),
        ]))
        #expect(state.isResolved("ap-201"))
        #expect(state.resolve("ap-201", .approved) == nil)
        #expect(state.resolve("ap-201", .rejected) == nil)
    }

    @Test func onlyApprovingDrivesTheHaptic() {
        var state = AIEToolApprovalState()
        _ = state.resolve("a", .rejected)
        #expect(state.approvedCount == 0)
        _ = state.resolve("b", .approved)
        _ = state.resolve("b", .approved)
        #expect(state.approvedCount == 1)
    }

    @Test func newApprovalCanBeAnswered() {
        var state = AIEToolApprovalState()
        _ = state.resolve("ap-201", .approved)
        #expect(!state.isResolved("ap-999"))
        #expect(state.resolve("ap-999", .rejected) != nil)
    }

    // MARK: - Rendering

    @MainActor
    @Test func everyFixtureCaseRenders() throws {
        for testCase in try AIEFixtures.cases("tool", of: AIEToolData.self) {
            let renderer = ImageRenderer(content: AIEToolView(data: testCase.data).frame(width: 360))
            let image = try #require(renderer.cgImage, "\(testCase.name)")
            #expect(image.height >= 16, "\(testCase.name)")
        }
    }

    #if os(macOS)
    @MainActor
    @Test func detailTakesNoSpaceUntilOpen() throws {
        func height(_ data: AIEToolData) -> CGFloat {
            NSHostingView(rootView: AIEToolView(data: data).frame(width: 360)).fittingSize.height
        }
        var data = try fixture("output available")
        let closed = height(data)
        data.defaultOpen = true
        #expect(height(data) > closed)
    }
    #endif
}
