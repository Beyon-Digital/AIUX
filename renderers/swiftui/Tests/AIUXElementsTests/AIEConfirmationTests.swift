import SwiftUI
import Testing
@testable import AIUXElements

@Suite struct AIEConfirmationTests {
    private struct Expected {
        let title: String
        var approved = true
        var status = AIETraceStatus.done
        var pending = false
    }

    private let expected: [String: Expected] = [
        "approval requested": Expected(title: "Run a shell command?", pending: true),
        "approval responded": Expected(title: "Approved", status: .running),
        "approved": Expected(title: "Approved"),
        "denied": Expected(title: "Denied", approved: false),
    ]

    private func fixture(_ name: String) throws -> AIEConfirmationData {
        try AIEFixtures.data("confirmation", name, of: AIEConfirmationData.self)
    }

    @Test func everyFixtureCaseHasAnExpectation() throws {
        let names = try AIEFixtures.cases("confirmation", of: AIEConfirmationData.self).map(\.name)
        #expect(names.sorted() == expected.keys.sorted())
    }

    @Test func describesEveryFixtureCase() throws {
        for testCase in try AIEFixtures.cases("confirmation", of: AIEConfirmationData.self) {
            let want = try #require(expected[testCase.name])
            let got = AIEConfirmationPresentation(data: testCase.data)
            #expect(got.isPending == want.pending, "\(testCase.name)")
            #expect(got.title == want.title, "\(testCase.name)")
            #expect(got.approved == want.approved, "\(testCase.name)")
            #expect(got.status == want.status, "\(testCase.name)")
        }
    }

    @Test func pendingKeepsTheDescription() throws {
        let got = AIEConfirmationPresentation(data: try fixture("approval requested"))
        #expect(got.description == "npm test -- --watch=false in the web package.")
    }

    @Test func resolvedDropsTheDescription() throws {
        let got = AIEConfirmationPresentation(data: try fixture("approved"))
        #expect(got.description == nil)
    }

    @Test func missingApprovedFlagCountsAsApproved() {
        let data = AIEConfirmationData(id: "a", title: "t", state: .outputAvailable)
        let got = AIEConfirmationPresentation(data: data)
        #expect(got.title == "Approved")
        #expect(got.approved)
    }

    @Test func outputDeniedIsDeniedEvenWhenFlaggedApproved() {
        let data = AIEConfirmationData(id: "a", title: "t", state: .outputDenied, approved: true)
        let got = AIEConfirmationPresentation(data: data)
        #expect(got.title == "Denied")
        #expect(!got.approved)
        #expect(got.status == .done)
    }

    @Test func deniedResponseIsNotRunning() {
        let data = AIEConfirmationData(id: "a", title: "t", state: .approvalResponded, approved: false)
        let got = AIEConfirmationPresentation(data: data)
        #expect(got.title == "Denied")
        #expect(got.status == .done)
    }

    @Test func unknownWireStateStaysPending() throws {
        let json = Data(#"{"id":"ap-9","title":"Ok?","state":"something-new"}"#.utf8)
        let data = try JSONDecoder().decode(AIEConfirmationData.self, from: json)
        #expect(data.state == .approvalRequested)
        #expect(AIEConfirmationPresentation(data: data).isPending)
    }

    @Test func approvingEmitsOnceForTheConfirmationID() throws {
        let data = try fixture("approval requested")
        var state = AIEToolApprovalState()
        let event = state.resolve(data.id, .approved)
        #expect(event == AIEEvent("aiux.approval.resolve", [
            "approvalId": .string("ap-101"),
            "decision": .string("approved"),
        ]))
        #expect(state.resolve(data.id, .rejected) == nil)
    }

    @Test func decliningEmitsRejected() throws {
        var state = AIEToolApprovalState()
        let event = state.resolve(try fixture("approval requested").id, .rejected)
        #expect(event?.payload["decision"] == .string("rejected"))
    }

    @MainActor
    @Test func everyFixtureCaseRenders() throws {
        for testCase in try AIEFixtures.cases("confirmation", of: AIEConfirmationData.self) {
            let renderer = ImageRenderer(content: AIEConfirmationView(data: testCase.data).frame(width: 360))
            let image = try #require(renderer.cgImage, "\(testCase.name)")
            #expect(image.height >= 16, "\(testCase.name)")
        }
    }
}
