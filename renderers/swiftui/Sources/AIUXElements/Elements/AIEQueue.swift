import SwiftUI

// MARK: - Presentation

/// Section titles for a queue. A nil title means the section is empty and hidden.
public struct AIEQueuePresentation: Equatable, Sendable {
    /// Pending or in-progress items, in order.
    public var todo: [AIEQueueItemData]
    /// Completed items, in order.
    public var completed: [AIEQueueItemData]

    public init(data: AIEQueueData) {
        todo = data.items.filter { $0.status != .completed }
        completed = data.items.filter { $0.status == .completed }
    }

    /// "N to do", or nil when nothing is left to do.
    public var todoTitle: String? { todo.isEmpty ? nil : "\(todo.count) to do" }

    /// "N completed", or nil when nothing is completed.
    public var completedTitle: String? { completed.isEmpty ? nil : "\(completed.count) completed" }
}

/// Icon and trace status for one queue item. `in_progress` runs only while streaming.
public struct AIEQueueItemPresentation: Equatable, Sendable {
    public var icon: AIEIconName
    public var status: AIETraceStatus

    public init(status: AIEQueueStatus, streaming: Bool) {
        switch status {
        case .completed:
            icon = .circleCheck
            self.status = .done
        case .inProgress:
            icon = .circleDot
            self.status = streaming ? .running : .done
        case .pending:
            icon = .circle
            self.status = .done
        }
    }
}

// MARK: - Slots

/// The queue column. Sections stack with gap 12.
public struct AIEQueue<Content: View>: View {
    private let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: AIESpace.s3) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A titled, collapsible group of items. The reader's choice survives while the section stays.
public struct AIEQueueSection<Content: View>: View {
    private let title: String
    private let icon: AIEIconName
    private let defaultOpen: Bool
    private let content: Content

    public init(
        title: String,
        icon: AIEIconName,
        defaultOpen: Bool = false,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.icon = icon
        self.defaultOpen = defaultOpen
        self.content = content()
    }

    public var body: some View {
        AIETraceCollapsible(automaticOpen: defaultOpen, status: .done, icon: icon, title: title) {
            content
        }
    }
}

/// One queued item. An item with a description expands to show it.
public struct AIEQueueItem: View {
    private let title: String
    private let status: AIEQueueStatus
    private let description: String?
    private let streaming: Bool

    public init(
        title: String,
        status: AIEQueueStatus = .pending,
        description: String? = nil,
        streaming: Bool = false
    ) {
        self.title = title
        self.status = status
        self.description = description
        self.streaming = streaming
    }

    public var body: some View {
        let presentation = AIEQueueItemPresentation(status: status, streaming: streaming)
        if let description, !description.isEmpty {
            AIETraceCollapsible(status: presentation.status, icon: presentation.icon, title: title) {
                Text(description)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } else {
            AIETraceLine(status: presentation.status, icon: presentation.icon, title: title)
        }
    }
}

// MARK: - Data view

/// A to-do list and a completed list. Empty sections are not drawn.
public struct AIEQueueView: View {
    private let data: AIEQueueData
    private let onEvent: AIEEventHandler

    /// Queues emit no events; `onEvent` keeps the data view signature shared by elements.
    public init(data: AIEQueueData, onEvent: @escaping AIEEventHandler = { _ in }) {
        self.data = data
        self.onEvent = onEvent
    }

    public var body: some View {
        let presentation = AIEQueuePresentation(data: data)
        let streaming = data.streaming == true
        AIEQueue {
            if let title = presentation.todoTitle {
                AIEQueueSection(title: title, icon: .listTodo, defaultOpen: true) {
                    ForEach(presentation.todo) { item in
                        queueItem(item, streaming: streaming)
                    }
                }
            }
            if let title = presentation.completedTitle {
                AIEQueueSection(title: title, icon: .listChecks) {
                    ForEach(presentation.completed) { item in
                        queueItem(item, streaming: streaming)
                    }
                }
            }
        }
    }

    private func queueItem(_ item: AIEQueueItemData, streaming: Bool) -> some View {
        AIEQueueItem(title: item.title, status: item.status, description: item.description, streaming: streaming)
    }
}
