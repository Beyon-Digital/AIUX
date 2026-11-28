import SwiftUI

/// SPEC size: output scrolls past this height.
private let aieTerminalMaxHeight: CGFloat = 256

// MARK: - Presentation

/// Title, trace status and default open state for a command.
public struct AIETerminalPresentation: Equatable, Sendable {
    public var title: String
    public var status: AIETraceStatus
    /// Opens once output arrives, unless the data says otherwise.
    public var isOpenByDefault: Bool

    public init(data: AIETerminalData) {
        let command = data.command ?? "command"
        let exitCode = data.exitCode
        if data.status == .running {
            title = "Running \(command)"
            status = .running
        } else if (exitCode != nil && exitCode != 0) || data.status == .error {
            if let exitCode, exitCode != 0 {
                title = "\(command) exited with code \(exitCode)"
            } else {
                title = "\(command) failed"
            }
            status = .error
        } else {
            title = "Ran \(command)"
            status = .done
        }
        isOpenByDefault = data.defaultOpen ?? !data.output.isEmpty
    }

    /// The output without escape sequences, one line per row. Copy puts this on the clipboard.
    public static func plainText(of output: String) -> String {
        aieHighlight(output, language: "ansi")
            .map { line in line.map(\.text).joined() }
            .joined(separator: "\n")
    }
}

// MARK: - Slots

/// Copies `text`, shows a check for two seconds and announces it.
private struct AIETerminalCopyButton: View {
    let text: String
    let disabled: Bool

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
        .disabled(disabled)
        .accessibilityLabel(copied ? "Copied" : "Copy output")
        .task(id: copies) {
            guard copied else { return }
            try? await Task.sleep(for: .seconds(2))
            if !Task.isCancelled { copied = false }
        }
    }
}

/// The scrolling ANSI output. Follows the end while the command runs.
private struct AIETerminalOutput: View {
    let output: String
    let running: Bool

    @AIEColors private var colors
    @State private var contentHeight: CGFloat?

    var body: some View {
        // A final newline would draw an empty last row.
        let trimmed = output.last?.isNewline == true ? String(output.dropLast()) : output
        let lines = aieHighlight(trimmed, language: "ansi")
        let shape = RoundedRectangle(cornerRadius: AIERadius.lg)

        ScrollView(.vertical) {
            Text(attributed(lines))
                .aieText(.xs, monospaced: true)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(AIESpace.s3)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        }
        .accessibilityLabel("Output")
        .defaultScrollAnchor(running ? .bottomLeading : .topLeading)
        .frame(height: contentHeight.map { min($0, aieTerminalMaxHeight) })
        .frame(maxHeight: aieTerminalMaxHeight)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(colors.card, in: shape)
        .overlay(shape.strokeBorder(colors.border, lineWidth: 1))
    }

    private func attributed(_ lines: [[AIEToken]]) -> AttributedString {
        var result = AttributedString()
        for (index, line) in lines.enumerated() {
            if index > 0 { result.append(AttributedString("\n")) }
            for token in line {
                var run = AttributedString(token.text)
                run.foregroundColor = color(of: token)
                if token.bold {
                    run.font = .system(.caption, design: .monospaced, weight: .semibold)
                }
                result.append(run)
            }
        }
        return result
    }

    /// The SGR palette, mapped onto the theme. Black and white read as body text.
    private func color(of token: AIEToken) -> Color {
        guard let ansi = token.ansi else { return colors.foreground }
        return switch ansi {
        case .black, .white: colors.foreground
        case .red: colors.destructive
        case .green: colors.success
        case .yellow: colors.warning
        case .blue: colors.syntaxNumber
        case .magenta: colors.syntaxFunction
        case .cyan: colors.syntaxString
        case .gray: colors.mutedForeground
        }
    }
}

// MARK: - Data view

/// A command and its output, as a collapsible trace line.
///
///     AIETerminalView(data: AIETerminalData(command: "ls", output: "README.md"))
public struct AIETerminalView: View {
    private let data: AIETerminalData
    private let onEvent: AIEEventHandler

    public init(data: AIETerminalData, onEvent: @escaping AIEEventHandler = { _ in }) {
        self.data = data
        self.onEvent = onEvent
    }

    public var body: some View {
        let presentation = AIETerminalPresentation(data: data)
        let hasOutput = !data.output.isEmpty

        AIETraceCollapsible(
            automaticOpen: presentation.isOpenByDefault,
            status: presentation.status,
            icon: .terminal,
            title: presentation.title,
            content: {
                if hasOutput {
                    AIETerminalOutput(output: data.output, running: data.status == .running)
                }
            },
            accessory: {
                HStack(spacing: AIESpace.s1) {
                    AIETerminalCopyButton(
                        text: AIETerminalPresentation.plainText(of: data.output),
                        disabled: !hasOutput
                    )
                    Button {
                        onEvent(AIEEvent("aiux.terminal.clear"))
                    } label: {
                        AIEIcon(.trash2)
                    }
                    .buttonStyle(.aie(.ghost, size: .iconSm))
                    .accessibilityLabel("Clear output")
                }
            }
        )
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
