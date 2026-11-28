import SwiftUI

// MARK: - Presentation

/// Trace status for a task item or header. Complete reads as done.
private func aieTaskLineStatus(_ status: AIEStepStatus) -> AIETraceStatus {
    switch status {
    case .complete: .done
    case .running: .running
    case .error: .error
    case .pending: .pending
    }
}

/// Title, trace status and default open state for a task list.
public struct AIETaskPresentation: Equatable, Sendable {
    public var title: String
    public var status: AIETraceStatus
    /// Open while running or pending, unless the data says otherwise.
    public var autoOpen: Bool

    public init(data: AIETaskData) {
        title = data.title
        status = aieTaskLineStatus(data.status)
        autoOpen = data.defaultOpen ?? (data.status == .running || data.status == .pending)
    }
}

/// Trace status and leading icon for one task item.
public struct AIETaskItemPresentation: Equatable, Sendable {
    public var status: AIETraceStatus
    public var icon: AIEIconName?

    public init(status: AIEStepStatus, icon: AIETaskIcon) {
        self.status = aieTaskLineStatus(status)
        switch icon {
        case .noIcon:
            self.icon = nil
        case .search:
            self.icon = .search
        case .file:
            self.icon = .fileText
        }
    }
}

// MARK: - Layout

/// Wraps subviews onto rows, left to right. Used for file names and badges.
struct AIETaskFlowLayout: Layout {
    var spacing: CGFloat = AIESpace.s1

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var widest: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(ProposedViewSize(width: maxWidth, height: nil))
            if x > 0, x + size.width > maxWidth {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            widest = max(widest, x - spacing)
        }
        return CGSize(width: min(widest, maxWidth), height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
            if x > bounds.minX, x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), anchor: .topLeading, proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

// MARK: - Slots

/// A task list as a collapsible trace. Pass its items as `AIETaskItem` rows.
///
///     AIETask(title: "Updating the lint config", status: .done) {
///         AIETaskItem(title: "Enable the import order rule", files: [".eslintrc.cjs"])
///     }
public struct AIETask<Content: View>: View {
    private let title: String
    private let status: AIETraceStatus
    private let automaticOpen: Bool
    private let content: Content

    /// The header carries no icon, matching the web twin.
    public init(
        title: String,
        status: AIETraceStatus = .done,
        automaticOpen: Bool = false,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.status = status
        self.automaticOpen = automaticOpen
        self.content = content()
    }

    public var body: some View {
        AIETraceCollapsible(
            automaticOpen: automaticOpen,
            status: status,
            title: title,
            content: { content },
            icon: { EmptyView() }
        )
    }
}

/// One file name, truncated to a single line in an outline pill.
private struct AIETaskFileChip: View {
    let name: String

    @AIEColors private var colors

    var body: some View {
        Text(name)
            .aieText(.xs, weight: .medium)
            .foregroundStyle(colors.foreground)
            .lineLimit(1)
            .truncationMode(.middle)
            .padding(.horizontal, AIESpace.s2)
            .padding(.vertical, AIESpace.s1)
            .overlay {
                RoundedRectangle(cornerRadius: AIERadius.full)
                    .strokeBorder(colors.border, lineWidth: 1)
            }
    }
}

/// One task line, with its files as badges beneath.
public struct AIETaskItem: View {
    private let title: String
    private let status: AIEStepStatus
    private let icon: AIETaskIcon
    private let files: [String]

    public init(title: String, status: AIEStepStatus = .pending, icon: AIETaskIcon = .noIcon, files: [String] = []) {
        self.title = title
        self.status = status
        self.icon = icon
        self.files = files
    }

    public var body: some View {
        let presentation = AIETaskItemPresentation(status: status, icon: icon)
        VStack(alignment: .leading, spacing: AIESpace.s1) {
            // Built from a closure so a nil icon leaves no glyph, not even the error circle.
            AIETraceLine(status: presentation.status, title: title) {
                if let name = presentation.icon {
                    AIEIcon(name)
                }
            }
            if !files.isEmpty {
                AIETaskFlowLayout(spacing: AIESpace.s1) {
                    ForEach(files, id: \.self) { file in
                        AIETaskFileChip(name: file)
                    }
                }
                .padding(.leading, presentation.icon == nil ? 0 : AIESpace.s6)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Data view

/// A task list drawn from data. Open while it runs; the reader's toggle wins.
public struct AIETaskView: View {
    private let data: AIETaskData
    private let onEvent: AIEEventHandler

    /// Task lists emit no events; `onEvent` keeps the data view signature shared by elements.
    public init(data: AIETaskData, onEvent: @escaping AIEEventHandler = { _ in }) {
        self.data = data
        self.onEvent = onEvent
    }

    public var body: some View {
        let presentation = AIETaskPresentation(data: data)
        AIETask(title: presentation.title, status: presentation.status, automaticOpen: presentation.autoOpen) {
            VStack(alignment: .leading, spacing: AIESpace.s2) {
                ForEach(data.items) { item in
                    AIETaskItem(title: item.title, status: item.status, icon: item.icon ?? .noIcon, files: item.files ?? [])
                }
            }
        }
    }
}
