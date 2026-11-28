import SwiftUI

// MARK: - Presentation

/// Trigger title and open state. `data.title` replaces the derived title.
public struct AIEChainOfThoughtPresentation: Equatable, Sendable {
    public var title: String
    /// The chain is still running, so the trigger shimmers.
    public var running: Bool
    /// Open while running, unless the data says otherwise.
    public var automaticallyOpen: Bool

    public init(data: AIEChainOfThoughtData) {
        let running = data.running ?? false
        let count = data.steps.count
        let steps = count == 1 ? "step" : "steps"
        title = data.title ?? (running ? "Researching" : "Researched in \(count) \(steps)")
        self.running = running
        automaticallyOpen = data.defaultOpen ?? running
    }

    public var status: AIETraceStatus { running ? .running : .done }

    /// Complete steps carry no status; the others map onto their trace status.
    public static func traceStatus(for status: AIEStepStatus) -> AIETraceStatus {
        switch status {
        case .complete: .done
        case .running: .running
        case .error: .error
        case .pending: .pending
        }
    }

    public static func icon(for status: AIEStepStatus) -> AIEIconName {
        switch status {
        case .complete: .circleCheck
        case .running: .circleDot
        case .error: .circleX
        case .pending: .circle
        }
    }
}

// MARK: - Slots

/// Result badges wrap onto rows, 4 pt apart (web: flex-wrap, gap 4).
private struct AIEChainOfThoughtResultsLayout: Layout {
    private func arrange(width: CGFloat, subviews: Subviews) -> (frames: [CGRect], size: CGSize) {
        var frames: [CGRect] = []
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var widest: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {
                x = 0
                y += rowHeight + AIESpace.s1
                rowHeight = 0
            }
            frames.append(CGRect(origin: CGPoint(x: x, y: y), size: size))
            x += size.width + AIESpace.s1
            rowHeight = max(rowHeight, size.height)
            widest = max(widest, x - AIESpace.s1)
        }
        return (frames, CGSize(width: widest, height: y + rowHeight))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let result = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        return CGSize(width: proposal.width ?? result.size.width, height: result.size.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = arrange(width: bounds.width, subviews: subviews)
        for (subview, frame) in zip(subviews, result.frames) {
            subview.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                proposal: ProposedViewSize(frame.size)
            )
        }
    }
}

/// One step: its trace line, then detail and result badges indented under the title.
private struct AIEChainOfThoughtStepView: View {
    let step: AIEChainOfThoughtStepData

    var body: some View {
        // Web indents detail and badges by ps-6, which is 24 pt.
        VStack(alignment: .leading, spacing: AIESpace.s2) {
            AIETraceLine(
                status: AIEChainOfThoughtPresentation.traceStatus(for: step.status),
                title: step.title
            ) {
                AIEIcon(AIEChainOfThoughtPresentation.icon(for: step.status))
            }
            if let detail = step.detail, !detail.isEmpty {
                AIEChainOfThoughtDetail(text: detail)
                    .padding(.leading, AIESpace.s6)
            }
            if let results = step.results, !results.isEmpty {
                AIEChainOfThoughtResultsLayout {
                    ForEach(Array(results.enumerated()), id: \.offset) { _, result in
                        AIEBadge(result)
                    }
                }
                .padding(.leading, AIESpace.s6)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct AIEChainOfThoughtDetail: View {
    let text: String

    @AIEColors private var colors

    var body: some View {
        Text(text)
            .aieText(.sm)
            .foregroundStyle(colors.mutedForeground)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Data view

/// A chain of thought drawn from data: a collapsible trail of research steps.
///
///     AIEChainOfThoughtView(data: AIEChainOfThoughtData(steps: [step], running: true))
public struct AIEChainOfThoughtView: View {
    private let data: AIEChainOfThoughtData

    public init(data: AIEChainOfThoughtData) {
        self.data = data
    }

    public var body: some View {
        let presentation = AIEChainOfThoughtPresentation(data: data)
        AIETraceCollapsible(
            automaticOpen: presentation.automaticallyOpen,
            status: presentation.status,
            title: presentation.title
        ) {
            VStack(alignment: .leading, spacing: AIESpace.s3) {
                ForEach(data.steps) { step in
                    AIEChainOfThoughtStepView(step: step)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
