import Foundation

/// Token and cost usage for a model turn.
public struct AIEContextData: Codable, Hashable, Sendable {
    public var usedTokens: Int
    public var maxTokens: Int
    public var inputTokens: Int?
    public var outputTokens: Int?
    public var reasoningTokens: Int?
    public var cachedTokens: Int?
    public var costUsd: Double?
    public var modelId: String?

    private enum CodingKeys: String, CodingKey {
        case usedTokens, maxTokens, inputTokens, outputTokens, reasoningTokens, cachedTokens, costUsd, modelId
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        usedTokens = try c.aieInt(forKey: .usedTokens)
        maxTokens = try c.aieInt(forKey: .maxTokens)
        inputTokens = try c.aieIntIfPresent(forKey: .inputTokens)
        outputTokens = try c.aieIntIfPresent(forKey: .outputTokens)
        reasoningTokens = try c.aieIntIfPresent(forKey: .reasoningTokens)
        cachedTokens = try c.aieIntIfPresent(forKey: .cachedTokens)
        costUsd = try c.decodeIfPresent(Double.self, forKey: .costUsd)
        modelId = try c.decodeIfPresent(String.self, forKey: .modelId)
    }

    public init(
        usedTokens: Int,
        maxTokens: Int,
        inputTokens: Int? = nil,
        outputTokens: Int? = nil,
        reasoningTokens: Int? = nil,
        cachedTokens: Int? = nil,
        costUsd: Double? = nil,
        modelId: String? = nil
    ) {
        self.usedTokens = usedTokens
        self.maxTokens = maxTokens
        self.inputTokens = inputTokens
        self.outputTokens = outputTokens
        self.reasoningTokens = reasoningTokens
        self.cachedTokens = cachedTokens
        self.costUsd = costUsd
        self.modelId = modelId
    }
}

/// One entry in a file tree.
public struct AIEFileTreeEntryData: Codable, Hashable, Sendable {
    public var path: String
    public var kind: AIEFileTreeEntryKind

    public init(path: String, kind: AIEFileTreeEntryKind = .file) {
        self.path = path
        self.kind = kind
    }
}

/// A file tree view.
public struct AIEFileTreeData: Codable, Hashable, Sendable {
    public var entries: [AIEFileTreeEntryData]
    public var selectedPath: String?
    /// Folder paths open on first render. Absent means all folders open.
    public var defaultExpanded: [String]?

    private enum CodingKeys: String, CodingKey {
        case entries, selectedPath, defaultExpanded
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        entries = try c.aieArray(AIEFileTreeEntryData.self, forKey: .entries)
        selectedPath = try c.decodeIfPresent(String.self, forKey: .selectedPath)
        defaultExpanded = try c.decodeIfPresent([String].self, forKey: .defaultExpanded)
    }

    public init(
        entries: [AIEFileTreeEntryData] = [],
        selectedPath: String? = nil,
        defaultExpanded: [String]? = nil
    ) {
        self.entries = entries
        self.selectedPath = selectedPath
        self.defaultExpanded = defaultExpanded
    }
}

/// A sentence with inline source citations.
public struct AIEInlineCitationData: Codable, Hashable, Sendable {
    /// Sentence the citation belongs to.
    public var text: String?
    public var sources: [AIESourceData]

    private enum CodingKeys: String, CodingKey {
        case text, sources
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        text = try c.decodeIfPresent(String.self, forKey: .text)
        sources = try c.aieArray(AIESourceData.self, forKey: .sources)
    }

    public init(text: String? = nil, sources: [AIESourceData] = []) {
        self.text = text
        self.sources = sources
    }
}

/// A collapsible list of sources.
public struct AIESourcesData: Codable, Hashable, Sendable {
    public var sources: [AIESourceData]
    public var defaultOpen: Bool?

    private enum CodingKeys: String, CodingKey {
        case sources, defaultOpen
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        sources = try c.aieArray(AIESourceData.self, forKey: .sources)
        defaultOpen = try c.decodeIfPresent(Bool.self, forKey: .defaultOpen)
    }

    public init(sources: [AIESourceData] = [], defaultOpen: Bool? = nil) {
        self.sources = sources
        self.defaultOpen = defaultOpen
    }
}

/// One suggested follow-up prompt.
public struct AIESuggestionItemData: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var label: String
    public var prompt: String?

    public init(id: String, label: String, prompt: String? = nil) {
        self.id = id
        self.label = label
        self.prompt = prompt
    }
}

/// A set of suggested prompts.
public struct AIESuggestionData: Codable, Hashable, Sendable {
    public var suggestions: [AIESuggestionItemData]

    private enum CodingKeys: String, CodingKey {
        case suggestions
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        suggestions = try c.aieArray(AIESuggestionItemData.self, forKey: .suggestions)
    }

    public init(suggestions: [AIESuggestionItemData] = []) {
        self.suggestions = suggestions
    }
}
