import SwiftUI

/// SPEC size: failure output scrolls past this height.
private let aieTestResultsMaxHeight: CGFloat = 256

// MARK: - Presentation

/// Title and trace status for a test run.
public struct AIETestResultsPresentation: Equatable, Sendable {
    public var title: String
    public var status: AIETraceStatus

    public init(data: AIETestResultsData) {
        let tests = data.suites.flatMap(\.tests)
        let failed = tests.filter { $0.status == .failed }.count
        let skipped = tests.filter { $0.status == .skipped }.count
        let running = tests.contains { $0.status == .running }

        var title = "Ran \(tests.count) tests, \(failed) failed"
        if skipped > 0 { title += ", \(skipped) skipped" }
        self.title = title

        let status: AIETraceStatus
        if failed > 0 {
            status = .error
        } else if running {
            status = .running
        } else {
            status = .done
        }
        self.status = status
    }

    /// Trace status of one test. Passed tests have none.
    public static func status(of test: AIETestCaseData) -> AIETraceStatus {
        switch test.status {
        case .failed: .error
        case .running: .running
        case .skipped: .pending
        case .passed: .done
        }
    }

    /// "842 ms" below a second, then "48s" or "1m 5s".
    public static func duration(_ milliseconds: Int) -> String {
        guard milliseconds >= 1000 else { return "\(milliseconds) ms" }
        let total = (milliseconds + 500) / 1000
        let minutes = total / 60
        let seconds = total % 60
        return minutes > 0 ? "\(minutes)m \(seconds)s" : "\(seconds)s"
    }
}

// MARK: - Slots

/// The icon for a run: spinner while running, circle-x on failure, circle-check otherwise.
private struct AIETestResultsIcon: View {
    let status: AIETraceStatus

    var body: some View {
        switch status {
        case .running: AIESpinner()
        case .error: AIEIcon(.circleX)
        case .done, .pending: AIEIcon(.circleCheck)
        }
    }
}

/// The icon for one test: x, circle-dashed, spinner or check.
private struct AIETestCaseIcon: View {
    let status: AIETestStatus

    var body: some View {
        switch status {
        case .failed: AIEIcon(.x)
        case .skipped: AIEIcon(.circleDashed)
        case .running: AIESpinner()
        case .passed: AIEIcon(.check)
        }
    }
}

/// One test. A failed test with an error opens to show it.
private struct AIETestCaseView: View {
    let test: AIETestCaseData

    var body: some View {
        let status = AIETestResultsPresentation.status(of: test)
        let description = test.durationMs.map { AIETestResultsPresentation.duration($0) }
        let error = test.status == .failed ? (test.errorStack ?? test.errorMessage) : nil

        if let error {
            AIETraceCollapsible(
                status: status,
                title: test.name,
                description: description,
                content: {
                    AIECodeBlock(
                        code: error,
                        wrap: true,
                        size: .sm,
                        destructive: true,
                        maxHeight: aieTestResultsMaxHeight,
                        showCopy: false
                    )
                },
                icon: { AIETestCaseIcon(status: test.status) }
            )
        } else {
            AIETraceLine(status: status, title: test.name, description: description) {
                AIETestCaseIcon(status: test.status)
            }
        }
    }
}

/// A file of tests. Open when any test in it failed.
private struct AIETestSuiteView: View {
    let suite: AIETestSuiteData

    var body: some View {
        let failed = suite.tests.filter { $0.status == .failed }.count

        AIETraceCollapsible(
            automaticOpen: failed > 0,
            status: failed > 0 ? .error : .done,
            title: "\(suite.name), \(suite.tests.count) tests, \(failed) failed",
            content: {
                ForEach(suite.tests.indices, id: \.self) { index in
                    AIETestCaseView(test: suite.tests[index])
                }
            },
            icon: { EmptyView() }
        )
    }
}

// MARK: - Data view

/// A test run as a collapsible trace line. Closed by default; a run with no suites is a plain line.
///
///     AIETestResultsView(data: AIETestResultsData(suites: []))
public struct AIETestResultsView: View {
    private let data: AIETestResultsData
    private let onEvent: AIEEventHandler

    public init(data: AIETestResultsData, onEvent: @escaping AIEEventHandler = { _ in }) {
        self.data = data
        self.onEvent = onEvent
    }

    public var body: some View {
        let presentation = AIETestResultsPresentation(data: data)

        if data.suites.isEmpty {
            AIETraceLine(status: presentation.status, title: presentation.title) {
                AIETestResultsIcon(status: presentation.status)
            }
        } else {
            AIETraceCollapsible(
                automaticOpen: data.defaultOpen ?? false,
                status: presentation.status,
                title: presentation.title,
                description: data.durationMs.map { AIETestResultsPresentation.duration($0) },
                content: {
                    ForEach(data.suites.indices, id: \.self) { index in
                        AIETestSuiteView(suite: data.suites[index])
                    }
                },
                icon: { AIETestResultsIcon(status: presentation.status) }
            )
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
