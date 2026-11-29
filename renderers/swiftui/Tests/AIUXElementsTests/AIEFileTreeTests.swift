import SwiftUI
import Testing
@testable import AIUXElements

@Suite struct AIEFileTreeTests {
    private let expectedNames: [String: [String]] = [
        "default": ["docs", "src", "package.json", "README.md"],
        "collapsed by default": ["src"],
        "missing parent folders": ["docs", "src"],
        "empty": [],
    ]

    private func entries(_ name: String) throws -> AIEFileTreeData {
        try AIEFixtures.data("file-tree", name, of: AIEFileTreeData.self)
    }

    private func node(_ path: String, in nodes: [AIEFileTreeNode]) -> AIEFileTreeNode? {
        for node in nodes {
            if node.path == path { return node }
            if let found = self.node(path, in: node.children) { return found }
        }
        return nil
    }

    // MARK: - Tree

    @Test func everyFixtureCaseHasAnExpectation() throws {
        let names = try AIEFixtures.cases("file-tree", of: AIEFileTreeData.self).map(\.name)
        #expect(names.sorted() == expectedNames.keys.sorted())
    }

    @Test func topLevelNamesMatchTheFixture() throws {
        for testCase in try AIEFixtures.cases("file-tree", of: AIEFileTreeData.self) {
            let want = try #require(expectedNames[testCase.name])
            let got = AIEFileTreePresentation(data: testCase.data).nodes.map(\.name)
            #expect(got == want, "\(testCase.name)")
        }
    }

    @Test func foldersSortBeforeFiles() throws {
        let nodes = AIEFileTreePresentation.tree(from: try entries("default").entries)
        let kinds = nodes.map(\.kind)
        let firstFile = try #require(kinds.firstIndex(of: .file))
        #expect(kinds[..<firstFile].allSatisfy { $0 == .folder })
        #expect(kinds[firstFile...].allSatisfy { $0 == .file })
    }

    @Test func createsMissingParentFolders() throws {
        let nodes = AIEFileTreePresentation.tree(from: try entries("missing parent folders").entries)
        let retry = try #require(node("src/api/errors/retry.ts", in: nodes))
        #expect(retry.kind == .file)
        #expect(retry.name == "retry.ts")
        let errors = try #require(node("src/api/errors", in: nodes))
        #expect(errors.kind == .folder)
        #expect(errors.children.map(\.path) == ["src/api/errors/retry.ts"])
        let data = try #require(node("src/data/données", in: nodes))
        #expect(data.kind == .folder)
        #expect(data.children.map(\.name) == ["utilisateurs.ts"])
    }

    @Test func parentOfAFileIsAFolderEvenWhenListedAsFile() {
        let nodes = AIEFileTreePresentation.tree(from: [
            AIEFileTreeEntryData(path: "lib", kind: .file),
            AIEFileTreeEntryData(path: "lib/a.ts", kind: .file),
        ])
        #expect(nodes.first?.kind == .folder)
    }

    @Test func emptyAndSlashOnlyPathsAreIgnored() {
        let nodes = AIEFileTreePresentation.tree(from: [
            AIEFileTreeEntryData(path: ""),
            AIEFileTreeEntryData(path: "/"),
        ])
        #expect(nodes.isEmpty)
    }

    // MARK: - Expansion

    @Test func foldersStartOpenWithoutDefaults() {
        #expect(AIEFileTreePresentation.isOpen("src", toggles: [:], defaultExpanded: nil))
    }

    @Test func defaultExpandedListsOpenFolders() {
        let defaults = ["src", "src/components"]
        #expect(AIEFileTreePresentation.isOpen("src", toggles: [:], defaultExpanded: defaults))
        #expect(!AIEFileTreePresentation.isOpen("src/lib", toggles: [:], defaultExpanded: defaults))
    }

    @Test func readerToggleWins() {
        #expect(!AIEFileTreePresentation.isOpen("src", toggles: ["src": false], defaultExpanded: nil))
        #expect(AIEFileTreePresentation.isOpen("src/lib", toggles: ["src/lib": true], defaultExpanded: []))
    }

    // MARK: - Rendering

    @MainActor
    @Test func everyFixtureCaseRenders() throws {
        for testCase in try AIEFixtures.cases("file-tree", of: AIEFileTreeData.self) {
            // An empty tree draws nothing, as the web twin does.
            if testCase.data.entries.isEmpty {
                #expect(AIEFileTreePresentation(data: testCase.data).nodes.isEmpty)
                continue
            }
            let renderer = ImageRenderer(content: AIEFileTreeView(data: testCase.data).frame(width: 360))
            let image = try #require(renderer.cgImage, "\(testCase.name)")
            #expect(image.height >= 16, "\(testCase.name)")
        }
    }
}
