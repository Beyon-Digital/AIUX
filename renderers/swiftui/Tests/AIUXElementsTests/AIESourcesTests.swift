import Foundation
import SwiftUI
import Testing
@testable import AIUXElements

@Suite struct AIESourcesTests {
    private struct Expected {
        let title: String
        let labels: [String]
        var automaticallyOpen = false
    }

    private let expected: [String: Expected] = [
        "several sources": Expected(
            title: "Used 3 sources",
            labels: ["Caching guide", "Cache invalidation in practice", "wiki.example-corp.net"]
        ),
        "single open": Expected(title: "Used 1 source", labels: ["Webhook retry policy"], automaticallyOpen: true),
        "duplicate urls": Expected(title: "Used 2 sources", labels: ["Caching guide", "Guide du cache 缓存指南"]),
        "empty": Expected(title: "Used 0 sources", labels: []),
    ]

    private func fixture(_ name: String) throws -> AIESourcesData {
        try AIEFixtures.data("sources", name, of: AIESourcesData.self)
    }

    // MARK: - Presentation

    @Test func everyFixtureCaseHasAnExpectation() throws {
        let names = try AIEFixtures.cases("sources", of: AIESourcesData.self).map(\.name)
        #expect(names.sorted() == expected.keys.sorted())
    }

    @Test func describesEveryFixtureCase() throws {
        for testCase in try AIEFixtures.cases("sources", of: AIESourcesData.self) {
            let want = try #require(expected[testCase.name])
            let got = AIESourcesPresentation(data: testCase.data)
            #expect(got.title == want.title, "\(testCase.name)")
            #expect(got.sources.map(AIESourcesPresentation.label(for:)) == want.labels, "\(testCase.name)")
            #expect(got.automaticallyOpen == want.automaticallyOpen, "\(testCase.name)")
        }
    }

    @Test func duplicateUrlsKeepTheFirstSource() throws {
        let got = AIESourcesPresentation(data: try fixture("duplicate urls"))
        #expect(got.sources.map(\.id) == ["s1", "s3"])
    }

    @Test func rowsAreIdentifiedByURLOrID() {
        let linked = AIESourceData(id: "a", url: "https://a.test")
        #expect(AIESourcesPresentation.key(for: linked) == "https://a.test")
        let keys = ["b", "c"].map { AIESourcesPresentation.key(for: AIESourceData(id: $0, url: "")) }
        #expect(Set(keys).count == 2)
    }

    @Test func pressEmitsCitationOpen() {
        let source = AIESourceData(id: "s3", url: "https://wiki.example-corp.net/platform/redis-ttl")
        #expect(AIESourcesPresentation.event(for: source) == AIEEvent("aiux.citation.open", [
            "sourceId": .string("s3"),
            "url": .string("https://wiki.example-corp.net/platform/redis-ttl"),
        ]))
    }

    @Test func blankTitleFallsBackToHost() {
        let source = AIESourceData(id: "s1", url: "https://support.example-vendor.com/a", title: "")
        #expect(AIESourcesPresentation.label(for: source) == "support.example-vendor.com")
    }

    // MARK: - Rendering

    @MainActor
    @Test func everyNonEmptyFixtureCaseRenders() throws {
        for testCase in try AIEFixtures.cases("sources", of: AIESourcesData.self) where !testCase.data.sources.isEmpty {
            let renderer = ImageRenderer(content: AIESourcesView(data: testCase.data).frame(width: 360))
            let image = try #require(renderer.cgImage, "\(testCase.name)")
            #expect(image.height >= 16, "\(testCase.name)")
        }
    }
}
