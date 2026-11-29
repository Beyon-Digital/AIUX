import SwiftUI
#if canImport(AIUXElements)
import AIUXElements
#endif

// MARK: - Message rendering (plan §8, §14)
//
// `AIMessage` renders one protocol message through the element library: the
// message is mapped to element data and each part is drawn by its element.
// Reference parts resolve their entities through the `aiuxRenderModel`
// environment — missing references degrade to placeholders.

/// One message in a conversation.
public struct AIMessage: View {
    @Environment(\.aiuxRenderModel) private var model
    @Environment(\.aiuxRemoteURLPolicy) private var remoteURLPolicy

    public let message: AIUXMessage

    public init(message: AIUXMessage) {
        self.message = message
    }

    public var body: some View {
        let chat = AIUXChatModel.single(message, in: model.snapshot, allowsImageURL: remoteURLPolicy)
        ForEach(AIUXConversationPresentation(model: chat).rows) { row in
            AIUXConversationRowView(row: row, model: chat)
        }
    }
}

// MARK: - Part dispatch

/// Renders a single typed part: element kinds through their element, the rest
/// through the protocol views. Unknown/missing data -> `AIUXUnsupported`.
public struct AIPartView: View {
    @Environment(\.aiuxRenderModel) private var model
    @Environment(\.aiuxRemoteURLPolicy) private var remoteURLPolicy

    public let part: AIUXPart
    private let messageID: String?

    public init(part: AIUXPart) {
        self.init(part: part, messageID: nil)
    }

    init(part: AIUXPart, messageID: String?) {
        self.part = part
        self.messageID = messageID
    }

    public var body: some View {
        switch part {
        case .tool(_, let toolId):
            if model.tool(toolId) != nil {
                element
            } else {
                AIUXUnsupported(kind: "tool reference", detail: toolId)
            }
        case .approval(_, let approvalId):
            if model.approval(approvalId) != nil {
                element
            } else {
                AIUXUnsupported(kind: "approval reference", detail: approvalId)
            }
        case .artifact(_, let artifactId):
            if let artifact = model.artifact(artifactId) {
                AIArtifactPreview(artifact: artifact)
            } else {
                AIUXUnsupported(kind: "artifact reference", detail: artifactId)
            }
        case .status(_, let text, let level):
            AIStatusLine(text: text, level: level)
        case .progress(_, let progress):
            AIProgressLine(progress: progress)
        case .surface(_, let surfaceId):
            if let tree = model.surface(surfaceId) {
                AISurface(tree: tree)
            } else {
                AIUXUnsupported(kind: "surface reference", detail: surfaceId)
            }
        case .error(_, let error):
            AIErrorPart(partId: part.id, messageId: messageID, error: error)
        case .unknown(_, let type):
            AIUXUnsupported(kind: "part", detail: type)
        case .text, .markdown, .code, .image, .attachment, .citation, .reasoning, .steps,
             .checkpoint, .suggestions, .fileTree, .stackTrace, .terminal, .testResults:
            element
        }
    }

    /// The part mapped on its own and drawn by elements.
    private var element: some View {
        let message = AIUXMessage(id: messageID ?? part.id, role: .assistant, parts: [part])
        let chat = AIUXChatModel.single(message, in: model.snapshot, allowsImageURL: remoteURLPolicy)
        return ForEach(chat.chat.messages) { data in
            AIUXMessageContent(message: data, thinking: false, model: chat, messageID: messageID)
        }
    }
}

// MARK: - Native part views

/// Inline `status` part.
struct AIStatusLine: View {
    @Environment(\.aiuxTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    let text: String
    let level: AIUXStatusLevel?

    var body: some View {
        let colors = theme.colors(for: colorScheme)
        Label(text, systemImage: aiuxStatusIcon(level))
            .font(theme.typography.caption)
            .foregroundStyle(colors.statusLevel(level))
            .accessibilityLabel("Status: \(text)")
    }
}

/// Inline `progress` part.
struct AIProgressLine: View {
    @Environment(\.aiuxTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    let progress: AIUXProgress

    var body: some View {
        let colors = theme.colors(for: colorScheme)
        VStack(alignment: .leading, spacing: theme.space(.xs)) {
            if let fraction = progress.fraction {
                ProgressView(value: fraction)
                    .tint(colors.accent)
            } else {
                ProgressView()
                    .tint(colors.accent)
            }
            if let label = progress.label {
                Text(label)
                    .font(theme.typography.caption)
                    .foregroundStyle(colors.muted)
            }
        }
        .accessibilityLabel("Progress: \(progress.label ?? "in progress")")
    }
}

/// `error` part with retry affordance — emits `aiux.error.retry`, never
/// retries itself.
struct AIErrorPart: View {
    @Environment(\.aiuxTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.aiuxAction) private var emit

    let partId: String
    let messageId: String?
    let error: AIUXError

    var body: some View {
        let colors = theme.colors(for: colorScheme)
        VStack(alignment: .leading, spacing: theme.space(.xs)) {
            Label(error.message, systemImage: "exclamationmark.triangle")
                .font(theme.typography.label)
            Text(error.code)
                .font(theme.typography.caption)
                .foregroundStyle(colors.muted)
            if error.retryable == true {
                Button("Retry") {
                    var payload: [String: AIUXJSONValue] = [
                        "partId": .string(partId),
                        "code": .string(error.code),
                    ]
                    if let messageId { payload["messageId"] = .string(messageId) }
                    emit(AIUXAction(id: AIUXAction.errorRetry, payload: payload))
                }
                .buttonStyle(.aie(.outline, size: .sm))
                .accessibilityHint("Asks the host to retry this operation")
            }
        }
        .foregroundStyle(colors.destructive)
        .padding(theme.space(.sm))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(colors.destructive.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: theme.radius.radius(.sm)))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Error \(error.code): \(error.message)")
    }
}

func aiuxStatusIcon(_ level: AIUXStatusLevel?) -> String {
    switch level {
    case .info, .none: return "info.circle"
    case .success: return "checkmark.circle"
    case .warning: return "exclamationmark.triangle"
    case .error: return "xmark.octagon"
    }
}
