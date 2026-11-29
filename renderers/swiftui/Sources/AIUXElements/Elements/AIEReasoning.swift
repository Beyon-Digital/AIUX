import SwiftUI

// MARK: - Presentation

/// Title, status and open state of model reasoning.
public struct AIEReasoningPresentation: Equatable, Sendable {
    public var title: String
    public var streaming: Bool
    /// The text has visible content, so the line opens to show it.
    public var hasText: Bool
    /// Open while streaming, closed afterwards, unless the data says otherwise.
    public var automaticallyOpen: Bool

    /// "Thinking" while streaming, then "Thought" or "Thought for Ns" (whole seconds, at least 1).
    public init(data: AIEReasoningData) {
        let streaming = data.streaming ?? false
        self.streaming = streaming
        hasText = !data.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        automaticallyOpen = data.defaultOpen ?? streaming
        if streaming {
            title = "Thinking"
        } else if let durationMs = data.durationMs {
            let seconds = Int((Double(durationMs) / 1000).rounded())
            title = "Thought for \(max(1, seconds))s"
        } else {
            title = "Thought"
        }
    }

    /// Renders anything: text to open, or a streaming "Thinking" line.
    public var isVisible: Bool { hasText || streaming }

    public var status: AIETraceStatus { streaming ? .running : .done }

    /// Emitted when a link in the reasoning text is tapped.
    public static func linkEvent(_ url: URL) -> AIEEvent {
        AIEEvent("aiux.link.open", ["url": .string(url.absoluteString)])
    }
}

// MARK: - Slots

/// Spinner while streaming, check once done.
private struct AIEReasoningIcon: View {
    let streaming: Bool

    var body: some View {
        if streaming {
            AIESpinner()
        } else {
            AIEIcon(.circleCheck)
        }
    }
}

// MARK: - Data view

/// Model reasoning drawn from data. Text is markdown in muted type.
///
///     AIEReasoningView(data: AIEReasoningData(text: "Comparing the caches", streaming: true))
public struct AIEReasoningView: View {
    private let data: AIEReasoningData
    private let onEvent: AIEEventHandler

    public init(data: AIEReasoningData, onEvent: @escaping AIEEventHandler = { _ in }) {
        self.data = data
        self.onEvent = onEvent
    }

    public var body: some View {
        let presentation = AIEReasoningPresentation(data: data)
        if presentation.hasText {
            AIETraceCollapsible(
                automaticOpen: presentation.automaticallyOpen,
                status: presentation.status,
                title: presentation.title
            ) {
                AIEMarkdown(data.text, streaming: presentation.streaming, onLink: { url in
                    onEvent(AIEReasoningPresentation.linkEvent(url))
                })
                .aieMarkdownStyle(.sm, muted: true)
            } icon: {
                AIEReasoningIcon(streaming: presentation.streaming)
            }
        } else if presentation.streaming {
            AIETraceLine(status: .running, title: "Thinking") {
                AIESpinner()
            }
        }
    }
}
