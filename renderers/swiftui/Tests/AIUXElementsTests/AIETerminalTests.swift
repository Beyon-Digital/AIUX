import SwiftUI
import Testing
@testable import AIUXElements

@Suite struct AIETerminalTests {
    private struct Expected {
        let title: String
        var status = AIETraceStatus.done
        var opens = true
    }

    private let expected: [String: Expected] = [
        "running": Expected(title: "Running npm run build", status: .running),
        "done": Expected(title: "Ran git status --short"),
        "failed": Expected(title: "pnpm test exited with code 1", status: .error),
        "unicode output": Expected(title: "Ran command"),
    ]

    private func fixture(_ name: String) throws -> AIETerminalData {
        try AIEFixtures.data("terminal", name, of: AIETerminalData.self)
    }

    // MARK: - Presentation

    @Test func everyFixtureCaseHasAnExpectation() throws {
        let names = try AIEFixtures.cases("terminal", of: AIETerminalData.self).map(\.name)
        #expect(names.sorted() == expected.keys.sorted())
    }

    @Test func describesEveryFixtureCase() throws {
        for testCase in try AIEFixtures.cases("terminal", of: AIETerminalData.self) {
            let want = try #require(expected[testCase.name])
            let got = AIETerminalPresentation(data: testCase.data)
            #expect(got.title == want.title, "\(testCase.name)")
            #expect(got.status == want.status, "\(testCase.name)")
            #expect(got.isOpenByDefault == want.opens, "\(testCase.name)")
        }
    }

    @Test func failedWithoutExitCodeFails() {
        let data = AIETerminalData(command: "make", output: "", status: .error)
        let got = AIETerminalPresentation(data: data)
        #expect(got.title == "make failed")
        #expect(got.status == .error)
    }

    @Test func zeroExitAfterErrorStatusIsStillAFailure() {
        let data = AIETerminalData(command: "make", output: "", status: .error, exitCode: 0)
        #expect(AIETerminalPresentation(data: data).title == "make failed")
    }

    @Test func closedUntilOutputArrives() {
        let empty = AIETerminalPresentation(data: AIETerminalData(command: "ls", output: ""))
        #expect(!empty.isOpenByDefault)
        let withOutput = AIETerminalPresentation(data: AIETerminalData(command: "ls", output: "a"))
        #expect(withOutput.isOpenByDefault)
    }

    @Test func defaultOpenOverridesOutputRule() {
        let data = AIETerminalData(command: "ls", output: "", defaultOpen: true)
        #expect(AIETerminalPresentation(data: data).isOpenByDefault)
    }

    @Test func missingCommandUsesPlaceholder() {
        #expect(AIETerminalPresentation(data: AIETerminalData(output: "x")).title == "Ran command")
    }

    @Test func plainTextDropsColourCodes() {
        let output = "\u{1b}[32mM\u{1b}[0m  src/app.ts\n\u{1b}[31m??\u{1b}[0m notes.txt\n"
        #expect(AIETerminalPresentation.plainText(of: output) == "M  src/app.ts\n?? notes.txt\n")
    }

    // MARK: - Rendering

    @MainActor
    @Test func everyFixtureCaseRenders() throws {
        for testCase in try AIEFixtures.cases("terminal", of: AIETerminalData.self) {
            let renderer = ImageRenderer(content: AIETerminalView(data: testCase.data).frame(width: 360))
            let image = try #require(renderer.cgImage, "\(testCase.name)")
            #expect(image.height >= 16, "\(testCase.name)")
        }
    }
}
