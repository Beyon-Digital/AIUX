import SwiftUI

/// SPEC size: the output block scrolls past this height.
private let aieSubagentOutputMaxHeight: CGFloat = 256

// MARK: - Presentation

/// Title, trace status and duration for a subagent run.
public struct AIESubagentPresentation: Equatable, Sendable {
    public var title: String
    public var status: AIETraceStatus
    /// "48s" or "1m 5s", or nil before the run reports a duration.
    public var description: String?
    /// Closed until the reader opens it, unless the data says otherwise.
    public var autoOpen: Bool

    public init(data: AIESubagentData) {
        let name = data.name
        switch data.status {
        case .complete:
            title = "Ran the \(name) agent"
            status = .done
        case .error:
            title = "Failed to run the \(name) agent"
            status = .error
        case .running:
            title = "Running the \(name) agent"
            status = .running
        case .pending:
            title = "Running the \(name) agent"
            status = .pending
        }
        description = data.durationMs.map(Self.duration)
        autoOpen = data.defaultOpen ?? false
    }

    /// Whole seconds, rounded; minutes appear from 60 seconds.
    static func duration(_ milliseconds: Int) -> String {
        let total = max(0, Int((Double(milliseconds) / 1000).rounded()))
        let minutes = total / 60
        let seconds = total % 60
        return minutes > 0 ? "\(minutes)m \(seconds)s" : "\(seconds)s"
    }
}

// MARK: - Slots

/// A subagent run as a collapsible trace, with its model as a badge.
public struct AIESubagent<Content: View>: View {
    private let title: String
    private let status: AIETraceStatus
    private let model: String?
    private let description: String?
    private let automaticOpen: Bool
    private let content: Content

    public init(
        title: String,
        status: AIETraceStatus = .done,
        model: String? = nil,
        description: String? = nil,
        automaticOpen: Bool = false,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.status = status
        self.model = model
        self.description = description
        self.automaticOpen = automaticOpen
        self.content = content()
    }

    public var body: some View {
        AIETraceCollapsible(
            automaticOpen: automaticOpen,
            status: status,
            icon: .bot,
            title: title,
            description: description,
            content: {
                VStack(alignment: .leading, spacing: AIESpace.s3) { content }
            },
            accessory: {
                if let model {
                    AIEBadge(model)
                }
            }
        )
    }
}

/// One call the subagent made, as a trace line.
public struct AIESubagentCall: View {
    private let title: String
    private let status: AIEStepStatus

    public init(title: String, status: AIEStepStatus = .pending) {
        self.title = title
        self.status = status
    }

    public var body: some View {
        let presentation = AIEStepPresentation(status)
        AIETraceLine(status: presentation.status, icon: presentation.icon, title: title)
    }
}

/// The subagent's output as a read-only, copyable code block.
public struct AIESubagentOutput: View {
    private let output: String

    public init(output: String) {
        self.output = output
    }

    public var body: some View {
        AIECodeBlock(
            code: output,
            language: "text",
            title: "Output",
            wrap: true,
            size: .sm,
            maxHeight: aieSubagentOutputMaxHeight
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Output")
    }
}

// MARK: - Data view

/// A subagent run drawn from data. Closed until the reader expands it.
public struct AIESubagentView: View {
    private let data: AIESubagentData
    private let onEvent: AIEEventHandler

    /// Subagent runs emit no events; `onEvent` keeps the data view signature shared by elements.
    public init(data: AIESubagentData, onEvent: @escaping AIEEventHandler = { _ in }) {
        self.data = data
        self.onEvent = onEvent
    }

    public var body: some View {
        let presentation = AIESubagentPresentation(data: data)
        AIESubagent(
            title: presentation.title,
            status: presentation.status,
            model: data.model,
            description: presentation.description,
            automaticOpen: presentation.autoOpen
        ) {
            if let task = data.task, !task.isEmpty {
                Text(task)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let tools = data.tools, !tools.isEmpty {
                AIETaskFlowLayout(spacing: AIESpace.s1) {
                    ForEach(tools, id: \.self) { tool in
                        AIEBadge(tool, variant: .outline)
                    }
                }
            }
            if let calls = data.calls, !calls.isEmpty {
                AIETrace {
                    ForEach(calls) { call in
                        AIESubagentCall(title: call.title, status: call.status)
                    }
                }
            }
            if let output = data.output, !output.isEmpty {
                AIESubagentOutput(output: output)
            }
        }
    }
}
