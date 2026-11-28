import SwiftUI
import Testing
@testable import AIUXElements

@Suite struct AIEInlineCitationTests {
    private let expected: [String: String?] = [
        "single source": "docs.example-runtime.dev",
        "several sources": "aws.example-cloud.dev +2",
        "no sentence": "github.example-org.dev",
        "no sources": String?.none,
    ]

    private func cases() throws -> [AIEFixtureCase<AIEInlineCitationData>] {
        try AIEFixtures.cases("inline-citation", of: AIEInlineCitationData.self)
    }

    @Test func everyFixtureCaseHasAnExpectation() throws {
        #expect(try cases().map(\.name).sorted() == expected.keys.sorted())
    }

    @Test func labelsEveryFixtureCase() throws {
        for testCase in try cases() {
            let want = try #require(expected[testCase.name])
            #expect(AIEInlineCitationPresentation(data: testCase.data).label == want, "\(testCase.name)")
        }
    }

    @Test func titleFallsBackToTheHost() {
        let source = AIESourceData(id: "s", url: "https://blog.example-eng.io/retries", title: "")
        #expect(AIEInlineCitationPresentation.title(of: source) == "blog.example-eng.io")
    }

    @Test func sourceWithoutURLIsLabelledByItsTitle() {
        let source = AIESourceData(id: "s", url: "", title: "Pagination notes")
        #expect(AIEInlineCitationPresentation(sources: [source]).label == "Pagination notes")
        #expect(AIEInlineCitationPresentation(sources: [AIESourceData(id: "x", url: "")]).label == "Source")
    }

    @Test(arguments: ["not a url", "", "mailto:a@example.com"])
    func urlWithoutHostStandsForItself(url: String) {
        #expect(AIEInlineCitationPresentation.host(of: url) == url)
    }

    @Test func openingEmitsTheSource() {
        let source = AIESourceData(id: "s1", url: "https://example.dev/a")
        #expect(AIEInlineCitationPresentation.openEvent(source) == AIEEvent("aiux.citation.open", [
            "sourceId": .string("s1"),
            "url": .string("https://example.dev/a"),
        ]))
    }

    @MainActor
    @Test func everyFixtureCaseRenders() throws {
        for testCase in try cases() {
            let renderer = ImageRenderer(content: AIEInlineCitationView(data: testCase.data).frame(width: 360))
            let image = try #require(renderer.cgImage, "\(testCase.name)")
            #expect(image.height >= 16, "\(testCase.name)")
        }
    }
}
