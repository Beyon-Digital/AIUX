import SwiftUI
import Testing
@testable import AIUXElements

@Suite struct AIETestResultsTests {
    private struct Expected {
        let title: String
        var status = AIETraceStatus.done
    }

    private let expected: [String: Expected] = [
        "failed": Expected(title: "Ran 4 tests, 2 failed", status: .error),
        "passed with skipped": Expected(title: "Ran 3 tests, 0 failed, 1 skipped"),
        "running": Expected(title: "Ran 3 tests, 0 failed", status: .running),
        "empty": Expected(title: "Ran 0 tests, 0 failed"),
    ]

    private func fixture(_ name: String) throws -> AIETestResultsData {
        try AIEFixtures.data("test-results", name, of: AIETestResultsData.self)
    }

    // MARK: - Presentation

    @Test func everyFixtureCaseHasAnExpectation() throws {
        let names = try AIEFixtures.cases("test-results", of: AIETestResultsData.self).map(\.name)
        #expect(names.sorted() == expected.keys.sorted())
    }

    @Test func describesEveryFixtureCase() throws {
        for testCase in try AIEFixtures.cases("test-results", of: AIETestResultsData.self) {
            let want = try #require(expected[testCase.name])
            let got = AIETestResultsPresentation(data: testCase.data)
            #expect(got.title == want.title, "\(testCase.name)")
            #expect(got.status == want.status, "\(testCase.name)")
        }
    }

    @Test func failureOutranksRunning() {
        let data = AIETestResultsData(suites: [
            AIETestSuiteData(name: "a", tests: [
                AIETestCaseData(name: "x", status: .failed),
                AIETestCaseData(name: "y", status: .running),
            ]),
        ])
        #expect(AIETestResultsPresentation(data: data).status == .error)
    }

    @Test func testStatusMapsEveryCase() {
        #expect(AIETestResultsPresentation.status(of: AIETestCaseData(name: "a", status: .passed)) == .done)
        #expect(AIETestResultsPresentation.status(of: AIETestCaseData(name: "a", status: .failed)) == .error)
        #expect(AIETestResultsPresentation.status(of: AIETestCaseData(name: "a", status: .running)) == .running)
        #expect(AIETestResultsPresentation.status(of: AIETestCaseData(name: "a", status: .skipped)) == .pending)
    }

    @Test(arguments: [
        (842, "842 ms"),
        (1000, "1s"),
        (8421, "8s"),
        (48_000, "48s"),
        (65_000, "1m 5s"),
    ])
    func formatsDurations(milliseconds: Int, text: String) {
        #expect(AIETestResultsPresentation.duration(milliseconds) == text)
    }

    // MARK: - Rendering

    @MainActor
    @Test func everyFixtureCaseRenders() throws {
        for testCase in try AIEFixtures.cases("test-results", of: AIETestResultsData.self) {
            let renderer = ImageRenderer(content: AIETestResultsView(data: testCase.data).frame(width: 360))
            let image = try #require(renderer.cgImage, "\(testCase.name)")
            #expect(image.height >= 16, "\(testCase.name)")
        }
    }
}
