import SwiftUI

// MARK: - Presentation

/// Icon and trace status for one step. Unknown statuses read as pending.
public struct AIEStepPresentation: Equatable, Sendable {
    public var icon: AIEIconName
    public var status: AIETraceStatus

    public init(_ status: AIEStepStatus) {
        switch status {
        case .complete:
            icon = .circleCheck
            self.status = .done
        case .running:
            icon = .circleDot
            self.status = .running
        case .error:
            icon = .circleX
            self.status = .error
        case .pending:
            icon = .circle
            self.status = .pending
        }
    }
}

/// Title, progress and trace status for a plan.
public struct AIEPlanPresentation: Equatable, Sendable {
    public var title: String
    /// "N of M done", counting complete steps.
    public var description: String
    /// `.running` while the plan streams; `.done` once it settles.
    public var status: AIETraceStatus
    /// Open until the reader toggles, unless the data says otherwise.
    public var autoOpen: Bool

    public init(data: AIEPlanData) {
        let total = data.steps.count
        let done = data.steps.filter { $0.status == .complete }.count
        title = "Plan: \(data.title)"
        description = "\(done) of \(total) done"
        status = data.streaming == true ? .running : .done
        autoOpen = data.defaultOpen ?? true
    }
}

// MARK: - Slots

/// SPEC size: step detail is indented past the 16 pt icon.
private let aiePlanDetailIndent: CGFloat = AIESpace.s6

/// A plan as a collapsible trace. Open by default; the reader's toggle wins.
///
///     AIEPlan(title: "Plan: Migrate", description: "1 of 3 done", status: .running) {
///         AIEPlanStep(title: "Add the secret", status: .complete)
///     }
public struct AIEPlan<Content: View>: View {
    private let title: String
    private let status: AIETraceStatus
    private let description: String?
    private let automaticOpen: Bool
    private let content: Content

    public init(
        title: String,
        status: AIETraceStatus = .done,
        description: String? = nil,
        automaticOpen: Bool = true,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.status = status
        self.description = description
        self.automaticOpen = automaticOpen
        self.content = content()
    }

    public var body: some View {
        AIETraceCollapsible(
            automaticOpen: automaticOpen,
            status: status,
            icon: .route,
            title: title,
            description: description
        ) {
            content
        }
    }
}

/// One plan step with its optional detail beneath.
public struct AIEPlanStep: View {
    private let title: String
    private let status: AIEStepStatus
    private let detail: String?

    @AIEColors private var colors

    public init(title: String, status: AIEStepStatus = .pending, detail: String? = nil) {
        self.title = title
        self.status = status
        self.detail = detail
    }

    public var body: some View {
        let presentation = AIEStepPresentation(status)
        VStack(alignment: .leading, spacing: AIESpace.s1) {
            AIETraceLine(status: presentation.status, icon: presentation.icon, title: title)
            if let detail, !detail.isEmpty {
                Text(detail)
                    .aieText(.sm)
                    .foregroundStyle(colors.mutedForeground)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, aiePlanDetailIndent)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The plan's own description, shown above the steps.
private struct AIEPlanDescriptionText: View {
    let text: String

    @AIEColors private var colors

    var body: some View {
        Text(text)
            .aieText(.sm)
            .foregroundStyle(colors.mutedForeground)
            .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - Data view

/// A plan drawn from data.
public struct AIEPlanView: View {
    private let data: AIEPlanData
    private let onEvent: AIEEventHandler

    /// Plans emit no events; `onEvent` keeps the data view signature shared by elements.
    public init(data: AIEPlanData, onEvent: @escaping AIEEventHandler = { _ in }) {
        self.data = data
        self.onEvent = onEvent
    }

    public var body: some View {
        let presentation = AIEPlanPresentation(data: data)
        AIEPlan(
            title: presentation.title,
            status: presentation.status,
            description: presentation.description,
            automaticOpen: presentation.autoOpen
        ) {
            if let text = data.description, !text.isEmpty {
                AIEPlanDescriptionText(text: text)
            }
            ForEach(data.steps) { step in
                AIEPlanStep(title: step.title, status: step.status, detail: step.detail)
            }
        }
    }
}
