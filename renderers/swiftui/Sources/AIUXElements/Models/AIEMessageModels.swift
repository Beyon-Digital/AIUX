import Foundation

/// File or media attached to a message or prompt.
public struct AIEAttachmentData: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var mediaType: String?
    public var url: String?
    public var sizeBytes: Int?
    public var state: AIEAttachmentState?
    /// 0...1 while uploading.
    public var progress: Double?
    public var errorText: String?

    private enum CodingKeys: String, CodingKey {
        case id, name, mediaType, url, sizeBytes, state, progress, errorText
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        mediaType = try c.decodeIfPresent(String.self, forKey: .mediaType)
        url = try c.decodeIfPresent(String.self, forKey: .url)
        sizeBytes = try c.aieIntIfPresent(forKey: .sizeBytes)
        state = try c.decodeIfPresent(AIEAttachmentState.self, forKey: .state)
        progress = try c.decodeIfPresent(Double.self, forKey: .progress)
        errorText = try c.decodeIfPresent(String.self, forKey: .errorText)
    }

    public init(
        id: String,
        name: String,
        mediaType: String? = nil,
        url: String? = nil,
        sizeBytes: Int? = nil,
        state: AIEAttachmentState? = nil,
        progress: Double? = nil,
        errorText: String? = nil
    ) {
        self.id = id
        self.name = name
        self.mediaType = mediaType
        self.url = url
        self.sizeBytes = sizeBytes
        self.state = state
        self.progress = progress
        self.errorText = errorText
    }
}

/// A cited web or document source. Falls back to the URL host name for `title`.
public struct AIESourceData: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var url: String
    public var title: String?
    public var quote: String?

    public init(id: String, url: String, title: String? = nil, quote: String? = nil) {
        self.id = id
        self.url = url
        self.title = title
        self.quote = quote
    }
}

/// A message in a standalone message element.
public struct AIEMessageData: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var role: AIEMessageRole
    /// Markdown.
    public var text: String
    public var streaming: Bool?
    public var attachments: [AIEAttachmentData]?
    public var header: String?
    public var footer: String?
    public var avatarUrl: String?
    public var avatarName: String?
    /// Footer action buttons, in order.
    public var actions: [AIEMessageAction]?
    public var feedback: AIEFeedback?
    public var errorText: String?

    public init(
        id: String,
        role: AIEMessageRole,
        text: String,
        streaming: Bool? = nil,
        attachments: [AIEAttachmentData]? = nil,
        header: String? = nil,
        footer: String? = nil,
        avatarUrl: String? = nil,
        avatarName: String? = nil,
        actions: [AIEMessageAction]? = nil,
        feedback: AIEFeedback? = nil,
        errorText: String? = nil
    ) {
        self.id = id
        self.role = role
        self.text = text
        self.streaming = streaming
        self.attachments = attachments
        self.header = header
        self.footer = footer
        self.avatarUrl = avatarUrl
        self.avatarName = avatarName
        self.actions = actions
        self.feedback = feedback
        self.errorText = errorText
    }
}

/// A message inside a chat. `text` is optional because a message may be parts-only.
public struct AIEChatMessageData: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var role: AIEMessageRole
    /// Markdown.
    public var text: String?
    public var parts: [AIEChatPartData]?
    public var streaming: Bool?
    public var attachments: [AIEAttachmentData]?
    public var header: String?
    public var footer: String?
    public var avatarUrl: String?
    public var avatarName: String?
    /// Footer action buttons, in order.
    public var actions: [AIEMessageAction]?
    public var feedback: AIEFeedback?
    public var errorText: String?
    /// Ids of the text parts drawn as written. Absent: all of them unless the
    /// assistant wrote the message.
    public var literalTextParts: [String]?

    public init(
        id: String,
        role: AIEMessageRole,
        text: String? = nil,
        parts: [AIEChatPartData]? = nil,
        streaming: Bool? = nil,
        attachments: [AIEAttachmentData]? = nil,
        header: String? = nil,
        footer: String? = nil,
        avatarUrl: String? = nil,
        avatarName: String? = nil,
        actions: [AIEMessageAction]? = nil,
        feedback: AIEFeedback? = nil,
        errorText: String? = nil,
        literalTextParts: [String]? = nil
    ) {
        self.id = id
        self.role = role
        self.text = text
        self.parts = parts
        self.streaming = streaming
        self.attachments = attachments
        self.header = header
        self.footer = footer
        self.avatarUrl = avatarUrl
        self.avatarName = avatarName
        self.actions = actions
        self.feedback = feedback
        self.errorText = errorText
        self.literalTextParts = literalTextParts
    }

    /// Only the assistant's text is markdown; see `literalTextParts`.
    public func isLiteral(textPartID: String) -> Bool {
        literalTextParts?.contains(textPartID) ?? (role != .assistant)
    }
}

/// One selectable model.
public struct AIEModelOptionData: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var provider: String?
    public var description: String?

    public init(id: String, name: String, provider: String? = nil, description: String? = nil) {
        self.id = id
        self.name = name
        self.provider = provider
        self.description = description
    }
}

/// One selectable reasoning effort level.
public struct AIEEffortOptionData: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var label: String

    public init(id: String, label: String) {
        self.id = id
        self.label = label
    }
}

/// Model and effort picker shown inside a prompt input.
public struct AIEModelSelectorData: Codable, Hashable, Sendable {
    public var models: [AIEModelOptionData]
    public var selectedModelId: String
    public var efforts: [AIEEffortOptionData]?
    public var selectedEffortId: String?

    private enum CodingKeys: String, CodingKey {
        case models, selectedModelId, efforts, selectedEffortId
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        models = try c.aieArray(AIEModelOptionData.self, forKey: .models)
        selectedModelId = try c.decode(String.self, forKey: .selectedModelId)
        efforts = try c.decodeIfPresent([AIEEffortOptionData].self, forKey: .efforts)
        selectedEffortId = try c.decodeIfPresent(String.self, forKey: .selectedEffortId)
    }

    public init(
        models: [AIEModelOptionData] = [],
        selectedModelId: String,
        efforts: [AIEEffortOptionData]? = nil,
        selectedEffortId: String? = nil
    ) {
        self.models = models
        self.selectedModelId = selectedModelId
        self.efforts = efforts
        self.selectedEffortId = selectedEffortId
    }
}

/// The prompt box. `value` is initial or host-controlled text.
public struct AIEPromptInputData: Codable, Hashable, Sendable {
    public var value: String?
    public var placeholder: String?
    public var status: AIEChatStatus?
    public var attachments: [AIEAttachmentData]?
    public var canAttach: Bool?
    public var disabled: Bool?
    public var modelSelector: AIEModelSelectorData?

    public init(
        value: String? = nil,
        placeholder: String? = nil,
        status: AIEChatStatus? = nil,
        attachments: [AIEAttachmentData]? = nil,
        canAttach: Bool? = nil,
        disabled: Bool? = nil,
        modelSelector: AIEModelSelectorData? = nil
    ) {
        self.value = value
        self.placeholder = placeholder
        self.status = status
        self.attachments = attachments
        self.canAttach = canAttach
        self.disabled = disabled
        self.modelSelector = modelSelector
    }
}
