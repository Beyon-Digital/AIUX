import Foundation

/// Approval request attached to a tool call.
public struct AIEToolApprovalData: Codable, Hashable, Sendable, Identifiable {
    /// Approval id echoed back in `aiux.approval.resolve`.
    public var id: String
    public var title: String?
    public var description: String?

    public init(id: String, title: String? = nil, description: String? = nil) {
        self.id = id
        self.title = title
        self.description = description
    }
}

/// A tool call and its input and output.
public struct AIEToolData: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var state: AIEToolState
    /// Overrides the derived "Running x" / "Ran x" title.
    public var title: String?
    /// Free-form tool input.
    public var input: AIEJSONValue?
    /// Free-form tool output.
    public var output: AIEJSONValue?
    public var errorText: String?
    /// The chat is still streaming. A pending input after it stops is a failure.
    public var streaming: Bool?
    public var approval: AIEToolApprovalData?
    public var defaultOpen: Bool?

    public init(
        id: String,
        name: String,
        state: AIEToolState = .inputStreaming,
        title: String? = nil,
        input: AIEJSONValue? = nil,
        output: AIEJSONValue? = nil,
        errorText: String? = nil,
        streaming: Bool? = nil,
        approval: AIEToolApprovalData? = nil,
        defaultOpen: Bool? = nil
    ) {
        self.id = id
        self.name = name
        self.state = state
        self.title = title
        self.input = input
        self.output = output
        self.errorText = errorText
        self.streaming = streaming
        self.approval = approval
        self.defaultOpen = defaultOpen
    }
}

/// An approval prompt shown as its own element.
public struct AIEConfirmationData: Codable, Hashable, Sendable, Identifiable {
    /// Approval id echoed back in `aiux.approval.resolve`.
    public var id: String
    public var title: String
    public var description: String?
    public var state: AIEConfirmationState
    public var approved: Bool?
    /// Replaces "Approved" / "Denied" on the resolved trace line, e.g. "Expired".
    public var resolvedLabel: String?

    public init(
        id: String,
        title: String,
        description: String? = nil,
        state: AIEConfirmationState = .approvalRequested,
        approved: Bool? = nil,
        resolvedLabel: String? = nil
    ) {
        self.id = id
        self.title = title
        self.description = description
        self.state = state
        self.approved = approved
        self.resolvedLabel = resolvedLabel
    }
}

/// Output of a terminal command.
public struct AIETerminalData: Codable, Hashable, Sendable {
    public var command: String?
    /// May contain ANSI SGR colour codes.
    public var output: String
    public var status: AIETerminalStatus
    public var exitCode: Int?
    public var defaultOpen: Bool?

    public init(
        command: String? = nil,
        output: String,
        status: AIETerminalStatus = .done,
        exitCode: Int? = nil,
        defaultOpen: Bool? = nil
    ) {
        self.command = command
        self.output = output
        self.status = status
        self.exitCode = exitCode
        self.defaultOpen = defaultOpen
    }
}

/// One call made by a subagent.
public struct AIESubagentCallData: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var title: String
    public var status: AIEStepStatus

    public init(id: String, title: String, status: AIEStepStatus = .pending) {
        self.id = id
        self.title = title
        self.status = status
    }
}

/// A delegated subagent run.
public struct AIESubagentData: Codable, Hashable, Sendable {
    public var name: String
    public var status: AIEStepStatus
    public var model: String?
    public var durationMs: Int?
    public var task: String?
    public var tools: [String]?
    public var calls: [AIESubagentCallData]?
    public var output: String?
    public var defaultOpen: Bool?

    public init(
        name: String,
        status: AIEStepStatus = .pending,
        model: String? = nil,
        durationMs: Int? = nil,
        task: String? = nil,
        tools: [String]? = nil,
        calls: [AIESubagentCallData]? = nil,
        output: String? = nil,
        defaultOpen: Bool? = nil
    ) {
        self.name = name
        self.status = status
        self.model = model
        self.durationMs = durationMs
        self.task = task
        self.tools = tools
        self.calls = calls
        self.output = output
        self.defaultOpen = defaultOpen
    }
}

/// One frame of a stack trace.
public struct AIEStackFrameData: Codable, Hashable, Sendable {
    public var functionName: String?
    public var file: String?
    public var line: Int?
    public var column: Int?
    /// Framework or dependency frame; rendered dimmed. Wire key is `internal`.
    public var isInternal: Bool?

    private enum CodingKeys: String, CodingKey {
        case functionName, file, line, column
        case isInternal = "internal"
    }

    public init(
        functionName: String? = nil,
        file: String? = nil,
        line: Int? = nil,
        column: Int? = nil,
        isInternal: Bool? = nil
    ) {
        self.functionName = functionName
        self.file = file
        self.line = line
        self.column = column
        self.isInternal = isInternal
    }
}

/// An error with its stack frames.
public struct AIEStackTraceData: Codable, Hashable, Sendable {
    public var errorType: String?
    public var message: String
    public var frames: [AIEStackFrameData]
    /// Raw trace text.
    public var raw: String?
    public var defaultOpen: Bool?

    private enum CodingKeys: String, CodingKey {
        case errorType, message, frames, raw, defaultOpen
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        errorType = try c.decodeIfPresent(String.self, forKey: .errorType)
        message = try c.decode(String.self, forKey: .message)
        frames = try c.aieArray(AIEStackFrameData.self, forKey: .frames)
        raw = try c.decodeIfPresent(String.self, forKey: .raw)
        defaultOpen = try c.decodeIfPresent(Bool.self, forKey: .defaultOpen)
    }

    public init(
        errorType: String? = nil,
        message: String,
        frames: [AIEStackFrameData] = [],
        raw: String? = nil,
        defaultOpen: Bool? = nil
    ) {
        self.errorType = errorType
        self.message = message
        self.frames = frames
        self.raw = raw
        self.defaultOpen = defaultOpen
    }
}

/// One test case result.
public struct AIETestCaseData: Codable, Hashable, Sendable {
    public var name: String
    public var status: AIETestStatus
    public var durationMs: Int?
    public var errorMessage: String?
    public var errorStack: String?

    public init(
        name: String,
        status: AIETestStatus = .skipped,
        durationMs: Int? = nil,
        errorMessage: String? = nil,
        errorStack: String? = nil
    ) {
        self.name = name
        self.status = status
        self.durationMs = durationMs
        self.errorMessage = errorMessage
        self.errorStack = errorStack
    }
}

/// A named group of test cases.
public struct AIETestSuiteData: Codable, Hashable, Sendable {
    public var name: String
    public var tests: [AIETestCaseData]

    private enum CodingKeys: String, CodingKey {
        case name, tests
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decode(String.self, forKey: .name)
        tests = try c.aieArray(AIETestCaseData.self, forKey: .tests)
    }

    public init(name: String, tests: [AIETestCaseData] = []) {
        self.name = name
        self.tests = tests
    }
}

/// A test run result across suites.
public struct AIETestResultsData: Codable, Hashable, Sendable {
    public var suites: [AIETestSuiteData]
    public var durationMs: Int?
    public var defaultOpen: Bool?

    private enum CodingKeys: String, CodingKey {
        case suites, durationMs, defaultOpen
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        suites = try c.aieArray(AIETestSuiteData.self, forKey: .suites)
        durationMs = try c.decodeIfPresent(Int.self, forKey: .durationMs)
        defaultOpen = try c.decodeIfPresent(Bool.self, forKey: .defaultOpen)
    }

    public init(suites: [AIETestSuiteData] = [], durationMs: Int? = nil, defaultOpen: Bool? = nil) {
        self.suites = suites
        self.durationMs = durationMs
        self.defaultOpen = defaultOpen
    }
}
