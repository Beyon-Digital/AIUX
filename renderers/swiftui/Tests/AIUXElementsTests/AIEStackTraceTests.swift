import SwiftUI
import Testing
@testable import AIUXElements

@Suite struct AIEStackTraceTests {
    private struct Expected {
        let title: String
    }

    private let expected: [String: Expected] = [
        "node error": Expected(title: "Failed: TypeError: Cannot read properties of undefined (reading 'id')"),
        "timeout without frames": Expected(title: "Failed: Request timed out after 30 seconds"),
        "unicode message": Expected(title: "Failed: KeyError: Clé introuvable : données utilisateur 找不到键"),
    ]

    private func fixture(_ name: String) throws -> AIEStackTraceData {
        try AIEFixtures.data("stack-trace", name, of: AIEStackTraceData.self)
    }

    // MARK: - Presentation

    @Test func everyFixtureCaseHasAnExpectation() throws {
        let names = try AIEFixtures.cases("stack-trace", of: AIEStackTraceData.self).map(\.name)
        #expect(names.sorted() == expected.keys.sorted())
    }

    @Test func describesEveryFixtureCase() throws {
        for testCase in try AIEFixtures.cases("stack-trace", of: AIEStackTraceData.self) {
            let want = try #require(expected[testCase.name])
            let got = AIEStackTracePresentation(data: testCase.data)
            #expect(got.title == want.title, "\(testCase.name)")
            #expect(got.status == .error, "\(testCase.name)")
        }
    }

    @Test func rawTextIsCopiedWhenPresent() throws {
        let data = try fixture("node error")
        #expect(AIEStackTracePresentation.copyText(of: data) == data.raw)
    }

    @Test func formatsFramesWhenThereIsNoRawText() {
        let data = AIEStackTraceData(
            errorType: "TypeError",
            message: "boom",
            frames: [
                AIEStackFrameData(functionName: "load", file: "src/a.ts", line: 3, column: 9),
                AIEStackFrameData(functionName: nil, file: nil),
            ]
        )
        #expect(AIEStackTracePresentation.copyText(of: data) == """
        TypeError: boom
            at load (src/a.ts:3:9)
            at <anonymous>
        """)
    }

    @Test func emptyErrorTypeIsOmitted() {
        let data = AIEStackTraceData(errorType: "", message: "boom")
        #expect(AIEStackTracePresentation(data: data).title == "Failed: boom")
    }

    @Test func locationNeedsAFile() {
        #expect(AIEStackTracePresentation.location(of: AIEStackFrameData(line: 4)) == nil)
        #expect(AIEStackTracePresentation.location(of: AIEStackFrameData(file: "a.py", line: 4)) == "a.py:4")
    }

    // MARK: - Rendering

    @MainActor
    @Test func everyFixtureCaseRenders() throws {
        for testCase in try AIEFixtures.cases("stack-trace", of: AIEStackTraceData.self) {
            let renderer = ImageRenderer(content: AIEStackTraceView(data: testCase.data).frame(width: 360))
            let image = try #require(renderer.cgImage, "\(testCase.name)")
            #expect(image.height >= 16, "\(testCase.name)")
        }
    }
}
