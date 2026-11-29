import Foundation

/// One step of a chain of thought.
public struct AIEChainOfThoughtStepData: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var title: String
    public var status: AIEStepStatus
    public var detail: String?
    /// Rendered as secondary badges, e.g. host names.
    public var results: [String]?

    public init(
        id: String,
        title: String,
        status: AIEStepStatus = .pending,
        detail: String? = nil,
        results: [String]? = nil
    ) {
        self.id = id
        self.title = title
        self.status = status
        self.detail = detail
        self.results = results
    }
}

/// A chain of thought made of research steps.
public struct AIEChainOfThoughtData: Codable, Hashable, Sendable {
    public var steps: [AIEChainOfThoughtStepData]
    public var running: Bool?
    /// Defaults to "Researching" / "Researched in N steps".
    public var title: String?
    public var defaultOpen: Bool?

    private enum CodingKeys: String, CodingKey {
        case steps, running, title, defaultOpen
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        steps = try c.aieArray(AIEChainOfThoughtStepData.self, forKey: .steps)
        running = try c.decodeIfPresent(Bool.self, forKey: .running)
        title = try c.decodeIfPresent(String.self, forKey: .title)
        defaultOpen = try c.decodeIfPresent(Bool.self, forKey: .defaultOpen)
    }

    public init(
        steps: [AIEChainOfThoughtStepData] = [],
        running: Bool? = nil,
        title: String? = nil,
        defaultOpen: Bool? = nil
    ) {
        self.steps = steps
        self.running = running
        self.title = title
        self.defaultOpen = defaultOpen
    }
}

/// A named checkpoint marker in a transcript.
public struct AIECheckpointData: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var label: String

    public init(id: String, label: String) {
        self.id = id
        self.label = label
    }
}

/// Model reasoning text. Absent `defaultOpen` means open while streaming, closed after.
public struct AIEReasoningData: Codable, Hashable, Sendable {
    public var text: String
    public var streaming: Bool?
    public var durationMs: Int?
    public var defaultOpen: Bool?

    private enum CodingKeys: String, CodingKey {
        case text, streaming, durationMs, defaultOpen
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        text = try c.decode(String.self, forKey: .text)
        streaming = try c.decodeIfPresent(Bool.self, forKey: .streaming)
        durationMs = try c.aieIntIfPresent(forKey: .durationMs)
        defaultOpen = try c.decodeIfPresent(Bool.self, forKey: .defaultOpen)
    }

    public init(
        text: String,
        streaming: Bool? = nil,
        durationMs: Int? = nil,
        defaultOpen: Bool? = nil
    ) {
        self.text = text
        self.streaming = streaming
        self.durationMs = durationMs
        self.defaultOpen = defaultOpen
    }
}

/// One item in a plan.
public struct AIEPlanStepData: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var title: String
    public var status: AIEStepStatus
    public var detail: String?

    public init(id: String, title: String, status: AIEStepStatus = .pending, detail: String? = nil) {
        self.id = id
        self.title = title
        self.status = status
        self.detail = detail
    }
}

/// A plan with ordered steps.
public struct AIEPlanData: Codable, Hashable, Sendable {
    public var title: String
    public var description: String?
    public var streaming: Bool?
    public var steps: [AIEPlanStepData]
    public var defaultOpen: Bool?

    private enum CodingKeys: String, CodingKey {
        case title, description, streaming, steps, defaultOpen
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        title = try c.decode(String.self, forKey: .title)
        description = try c.decodeIfPresent(String.self, forKey: .description)
        streaming = try c.decodeIfPresent(Bool.self, forKey: .streaming)
        steps = try c.aieArray(AIEPlanStepData.self, forKey: .steps)
        defaultOpen = try c.decodeIfPresent(Bool.self, forKey: .defaultOpen)
    }

    public init(
        title: String,
        description: String? = nil,
        streaming: Bool? = nil,
        steps: [AIEPlanStepData] = [],
        defaultOpen: Bool? = nil
    ) {
        self.title = title
        self.description = description
        self.streaming = streaming
        self.steps = steps
        self.defaultOpen = defaultOpen
    }
}

/// One entry in a queue.
public struct AIEQueueItemData: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var title: String
    public var status: AIEQueueStatus
    public var description: String?

    public init(id: String, title: String, status: AIEQueueStatus = .pending, description: String? = nil) {
        self.id = id
        self.title = title
        self.status = status
        self.description = description
    }
}

/// A list of queued work items.
public struct AIEQueueData: Codable, Hashable, Sendable {
    public var items: [AIEQueueItemData]
    /// The chat is streaming, so `in_progress` items show as running.
    public var streaming: Bool?

    private enum CodingKeys: String, CodingKey {
        case items, streaming
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        items = try c.aieArray(AIEQueueItemData.self, forKey: .items)
        streaming = try c.decodeIfPresent(Bool.self, forKey: .streaming)
    }

    public init(items: [AIEQueueItemData] = [], streaming: Bool? = nil) {
        self.items = items
        self.streaming = streaming
    }
}

/// One item in a task list.
public struct AIETaskItemData: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var title: String
    public var status: AIEStepStatus
    public var icon: AIETaskIcon?
    public var files: [String]?

    public init(
        id: String,
        title: String,
        status: AIEStepStatus = .pending,
        icon: AIETaskIcon? = nil,
        files: [String]? = nil
    ) {
        self.id = id
        self.title = title
        self.status = status
        self.icon = icon
        self.files = files
    }
}

/// A task with grouped sub-items.
public struct AIETaskData: Codable, Hashable, Sendable {
    public var title: String
    public var status: AIEStepStatus
    public var items: [AIETaskItemData]
    public var defaultOpen: Bool?

    private enum CodingKeys: String, CodingKey {
        case title, status, items, defaultOpen
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        title = try c.decode(String.self, forKey: .title)
        status = try c.decode(AIEStepStatus.self, forKey: .status)
        items = try c.aieArray(AIETaskItemData.self, forKey: .items)
        defaultOpen = try c.decodeIfPresent(Bool.self, forKey: .defaultOpen)
    }

    public init(
        title: String,
        status: AIEStepStatus = .pending,
        items: [AIETaskItemData] = [],
        defaultOpen: Bool? = nil
    ) {
        self.title = title
        self.status = status
        self.items = items
        self.defaultOpen = defaultOpen
    }
}
