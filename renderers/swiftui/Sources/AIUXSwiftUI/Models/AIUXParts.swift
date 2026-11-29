import Foundation
#if canImport(AIUXElements)
import AIUXElements
#endif

// MARK: - Protocol 0.2 part payloads (ADR 0008)
//
// Leaf shapes that are identical on the wire and in the element contract share
// one type. Unknown enum values decode to the element's first case.

public typealias AIUXStepStatus = AIEStepStatus
public typealias AIUXAttachmentState = AIEAttachmentState
public typealias AIUXSuggestionItem = AIESuggestionItemData
public typealias AIUXFileTreeEntry = AIEFileTreeEntryData
public typealias AIUXStackFrame = AIEStackFrameData
public typealias AIUXTerminalStatus = AIETerminalStatus
public typealias AIUXTestCase = AIETestCaseData
public typealias AIUXTestSuite = AIETestSuiteData

/// Streaming state of a `reasoning` part. Unknown wire values decode to `.done`.
public enum AIUXReasoningState: String, Codable, Sendable {
    case done, streaming

    public init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = AIUXReasoningState(rawValue: raw) ?? .done
    }
}

/// How a `steps` part is presented. A part with an unknown variant decodes to
/// `AIUXPart.unknown`.
public enum AIUXStepsVariant: String, Codable, Sendable {
    case chainOfThought, plan, task, queue, subagent
}

/// One entry of a `steps` part; entries may nest.
public struct AIUXStepItem: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var title: String
    public var status: AIUXStepStatus
    public var detail: String?
    public var results: [String]?
    public var icon: String?
    public var files: [String]?
    public var items: [AIUXStepItem]?

    public init(id: String, title: String, status: AIUXStepStatus = .pending) {
        self.id = id
        self.title = title
        self.status = status
    }
}

/// Body of a `steps` part: chain of thought, plan, task, queue or subagent.
public struct AIUXSteps: Codable, Equatable, Sendable {
    public var variant: AIUXStepsVariant
    public var title: String?
    public var description: String?
    public var status: AIUXStepStatus?
    public var items: [AIUXStepItem]
    public var model: String?
    public var durationMs: Int?
    public var task: String?
    public var tools: [String]?
    public var output: String?

    public init(variant: AIUXStepsVariant, items: [AIUXStepItem] = []) {
        self.variant = variant
        self.items = items
    }

    private enum CodingKeys: String, CodingKey {
        case variant, title, description, status, items, model, durationMs, task, tools, output
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        variant = try c.decode(AIUXStepsVariant.self, forKey: .variant)
        title = try c.decodeIfPresent(String.self, forKey: .title)
        description = try c.decodeIfPresent(String.self, forKey: .description)
        status = try c.decodeIfPresent(AIUXStepStatus.self, forKey: .status)
        items = try c.decodeIfPresent([AIUXStepItem].self, forKey: .items) ?? []
        model = try c.decodeIfPresent(String.self, forKey: .model)
        durationMs = try c.aieIntIfPresent(forKey: .durationMs)
        task = try c.decodeIfPresent(String.self, forKey: .task)
        tools = try c.decodeIfPresent([String].self, forKey: .tools)
        output = try c.decodeIfPresent(String.self, forKey: .output)
    }
}

/// Body of a `stackTrace` part.
public struct AIUXStackTrace: Codable, Equatable, Sendable {
    public var errorType: String?
    public var message: String
    public var frames: [AIUXStackFrame]
    public var raw: String?

    public init(message: String, frames: [AIUXStackFrame] = []) {
        self.message = message
        self.frames = frames
    }

    private enum CodingKeys: String, CodingKey { case errorType, message, frames, raw }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        errorType = try c.decodeIfPresent(String.self, forKey: .errorType)
        message = try c.decodeIfPresent(String.self, forKey: .message) ?? ""
        frames = try c.decodeIfPresent([AIUXStackFrame].self, forKey: .frames) ?? []
        raw = try c.decodeIfPresent(String.self, forKey: .raw)
    }
}

/// Body of a `terminal` part (`text.delta` appends to `output`).
public struct AIUXTerminal: Codable, Equatable, Sendable {
    public var command: String?
    public var output: String
    public var status: AIUXTerminalStatus
    public var exitCode: Int?

    public init(output: String = "", status: AIUXTerminalStatus = .done) {
        self.output = output
        self.status = status
    }

    private enum CodingKeys: String, CodingKey { case command, output, status, exitCode }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        command = try c.decodeIfPresent(String.self, forKey: .command)
        output = try c.decodeIfPresent(String.self, forKey: .output) ?? ""
        status = try c.decodeIfPresent(AIUXTerminalStatus.self, forKey: .status) ?? .done
        exitCode = try c.aieIntIfPresent(forKey: .exitCode)
    }
}

/// Body of a `testResults` part.
public struct AIUXTestResults: Codable, Equatable, Sendable {
    public var suites: [AIUXTestSuite]
    public var durationMs: Int?

    public init(suites: [AIUXTestSuite] = []) {
        self.suites = suites
    }

    private enum CodingKeys: String, CodingKey { case suites, durationMs }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        suites = try c.decodeIfPresent([AIUXTestSuite].self, forKey: .suites) ?? []
        durationMs = try c.aieIntIfPresent(forKey: .durationMs)
    }
}

/// Token and cost usage of a run (`Run.usage`).
public struct AIUXUsage: Codable, Equatable, Sendable {
    public var inputTokens: Int?
    public var outputTokens: Int?
    public var reasoningTokens: Int?
    public var cachedTokens: Int?
    public var totalTokens: Int?
    /// Context window size.
    public var maxTokens: Int?
    public var costUsd: Double?
    public var modelId: String?

    public init() {}

    private enum CodingKeys: String, CodingKey {
        case inputTokens, outputTokens, reasoningTokens, cachedTokens, totalTokens, maxTokens
        case costUsd, modelId
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        inputTokens = try c.aieIntIfPresent(forKey: .inputTokens)
        outputTokens = try c.aieIntIfPresent(forKey: .outputTokens)
        reasoningTokens = try c.aieIntIfPresent(forKey: .reasoningTokens)
        cachedTokens = try c.aieIntIfPresent(forKey: .cachedTokens)
        totalTokens = try c.aieIntIfPresent(forKey: .totalTokens)
        maxTokens = try c.aieIntIfPresent(forKey: .maxTokens)
        costUsd = try c.decodeIfPresent(Double.self, forKey: .costUsd)
        modelId = try c.decodeIfPresent(String.self, forKey: .modelId)
    }
}
