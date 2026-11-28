import SwiftUI

// MARK: - Presentation

/// Title and text for an error with its frames.
public struct AIEStackTracePresentation: Equatable, Sendable {
    public var title: String
    public var status: AIETraceStatus
    /// `TypeError: message`, or just the message when there is no type.
    public var summary: String

    public init(data: AIEStackTraceData) {
        summary = Self.summary(of: data)
        title = "Failed: \(summary)"
        status = .error
    }

    /// The raw trace when the data carries one, else a plain formatted trace.
    public static func copyText(of data: AIEStackTraceData) -> String {
        data.raw ?? formatted(data)
    }

    public static func summary(of data: AIEStackTraceData) -> String {
        if let type = data.errorType, !type.isEmpty {
            return "\(type): \(data.message)"
        }
        return data.message
    }

    /// `file:line:column`, or nil when the frame has no file.
    public static func location(of frame: AIEStackFrameData) -> String? {
        guard let file = frame.file, !file.isEmpty else { return nil }
        var parts = [file]
        if let line = frame.line { parts.append(String(line)) }
        if let column = frame.column { parts.append(String(column)) }
        return parts.joined(separator: ":")
    }

    /// Plain-text trace, one `at` line per frame.
    public static func formatted(_ data: AIEStackTraceData) -> String {
        var lines = [summary(of: data)]
        for frame in data.frames {
            let name = frame.functionName ?? "<anonymous>"
            if let location = location(of: frame) {
                lines.append("    at \(name) (\(location))")
            } else {
                lines.append("    at \(name)")
            }
        }
        return lines.joined(separator: "\n")
    }
}

// MARK: - Slots

/// Copies `text`, shows a check for two seconds and announces it.
private struct AIEStackTraceCopyButton: View {
    let text: String

    @State private var copies = 0
    @State private var copied = false

    var body: some View {
        Button {
            AIEClipboard.copy(text)
            copied = true
            copies += 1
            AccessibilityNotification.Announcement("Copied").post()
        } label: {
            AIEIcon(copied ? .check : .copy)
        }
        .buttonStyle(.aie(.ghost, size: .iconSm))
        .accessibilityLabel(copied ? "Copied" : "Copy stack trace")
        .task(id: copies) {
            guard copied else { return }
            try? await Task.sleep(for: .seconds(2))
            if !Task.isCancelled { copied = false }
        }
    }
}

private struct AIEStackTraceMessage: View {
    let text: String

    @AIEColors private var colors

    var body: some View {
        Text(text)
            .aieText(.sm, weight: .medium)
            .foregroundStyle(colors.foreground)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            .textSelection(.enabled)
    }
}

/// One frame. Internal frames are dimmed; a file reference opens the frame.
private struct AIEStackTraceFrame: View {
    let frame: AIEStackFrameData
    let onEvent: AIEEventHandler

    @AIEColors private var colors

    var body: some View {
        let name = frame.functionName ?? "<anonymous>"
        HStack(alignment: .firstTextBaseline, spacing: AIESpace.s2) {
            Text(name)
            if let file = frame.file, !file.isEmpty, let location = AIEStackTracePresentation.location(of: frame) {
                Button {
                    var payload: [String: AIEJSONValue] = ["file": .string(file)]
                    if let line = frame.line { payload["line"] = .number(Double(line)) }
                    if let column = frame.column { payload["column"] = .number(Double(column)) }
                    onEvent(AIEEvent("aiux.stacktrace.openFrame", payload))
                } label: {
                    Text(location)
                        .underline()
                        .foregroundStyle(colors.foreground)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .buttonStyle(.plain)
                .aieHitTarget()
            }
        }
        .aieText(.xs, monospaced: true)
        .opacity(frame.isInternal == true ? 0.6 : 1)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct AIEStackTraceFrames: View {
    let frames: [AIEStackFrameData]
    let onEvent: AIEEventHandler

    @AIEColors private var colors

    var body: some View {
        if !frames.isEmpty {
            VStack(alignment: .leading, spacing: AIESpace.s1) {
                ForEach(frames.indices, id: \.self) { index in
                    AIEStackTraceFrame(frame: frames[index], onEvent: onEvent)
                }
            }
            .padding(AIESpace.s2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(colors.muted, in: RoundedRectangle(cornerRadius: AIERadius.md))
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Stack frames")
        }
    }
}

// MARK: - Data view

/// An error with its message and frames. Closed by default.
///
///     AIEStackTraceView(data: AIEStackTraceData(message: "Request timed out"))
public struct AIEStackTraceView: View {
    private let data: AIEStackTraceData
    private let onEvent: AIEEventHandler

    public init(data: AIEStackTraceData, onEvent: @escaping AIEEventHandler = { _ in }) {
        self.data = data
        self.onEvent = onEvent
    }

    public var body: some View {
        let presentation = AIEStackTracePresentation(data: data)

        AIETraceCollapsible(
            automaticOpen: data.defaultOpen ?? false,
            status: presentation.status,
            icon: .circleX,
            title: presentation.title,
            content: {
                AIEStackTraceMessage(text: presentation.summary)
                AIEStackTraceFrames(frames: data.frames, onEvent: onEvent)
            },
            accessory: {
                AIEStackTraceCopyButton(text: AIEStackTracePresentation.copyText(of: data))
            }
        )
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
