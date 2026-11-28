import Foundation

public extension KeyedDecodingContainer {
    /// An integer that may arrive as a fraction: rounded, and clamped to `Int`,
    /// so one odd number never blanks an element.
    func aieInt(forKey key: Key) throws -> Int {
        if let value = try? decode(Int.self, forKey: key) { return value }
        let value = try decode(Double.self, forKey: key).rounded()
        return Int(exactly: value) ?? (value < 0 ? .min : .max)
    }

    /// `aieInt`, or nil for a missing or null value.
    func aieIntIfPresent(forKey key: Key) throws -> Int? {
        guard contains(key), try !decodeNil(forKey: key) else { return nil }
        return try aieInt(forKey: key)
    }
}

/// Decodes a missing or null array as empty.
extension KeyedDecodingContainer {
    func aieArray<T: Decodable>(_ type: T.Type, forKey key: Key) throws -> [T] {
        try decodeIfPresent([T].self, forKey: key) ?? []
    }
}

/// Status of a step, task, plan item, subagent or chain-of-thought entry.
/// Unknown wire values decode to `.pending`.
public enum AIEStepStatus: String, AIELenientEnum {
    case pending
    case running
    case complete
    case error
}

/// Chat or prompt status. Unknown wire values decode to `.ready`.
public enum AIEChatStatus: String, AIELenientEnum {
    case ready
    case submitted
    case streaming
    case error
}

/// Tool lifecycle state. Unknown wire values decode to `.inputStreaming`.
public enum AIEToolState: String, AIELenientEnum {
    case inputStreaming = "input-streaming"
    case inputAvailable = "input-available"
    case approvalRequested = "approval-requested"
    case approvalResponded = "approval-responded"
    case outputAvailable = "output-available"
    case outputError = "output-error"
    case outputDenied = "output-denied"
}

/// Alignment. Unknown wire values decode to `.start`.
public enum AIEAlign: String, AIELenientEnum {
    case start
    case end
}

/// Message author. Unknown wire values decode to `.assistant`.
public enum AIEMessageRole: String, AIELenientEnum {
    case assistant
    case user
    case system
}

/// Footer action on a message. Unknown wire values decode to `.copy`.
public enum AIEMessageAction: String, AIELenientEnum {
    case copy
    case retry
    case good
    case bad
    case edit
}

/// Message feedback. Unknown wire values decode to `.good`.
public enum AIEFeedback: String, AIELenientEnum {
    case good
    case bad
}

/// Attachment upload state. Unknown wire values decode to `.idle`.
public enum AIEAttachmentState: String, AIELenientEnum {
    case idle
    case done
    case uploading
    case processing
    case error
}

/// Approval confirmation state. Unknown wire values decode to `.approvalRequested`.
public enum AIEConfirmationState: String, AIELenientEnum {
    case approvalRequested = "approval-requested"
    case approvalResponded = "approval-responded"
    case outputAvailable = "output-available"
    case outputDenied = "output-denied"
}

/// File tree entry kind. Unknown wire values decode to `.file`.
public enum AIEFileTreeEntryKind: String, AIELenientEnum {
    case file
    case folder
}

/// Queue item status. Unknown wire values decode to `.pending`.
public enum AIEQueueStatus: String, AIELenientEnum {
    case pending
    case inProgress = "in_progress"
    case completed
}

/// Task item icon. Unknown wire values decode to `.noIcon`.
public enum AIETaskIcon: String, AIELenientEnum {
    case noIcon = "none"
    case search
    case file
}

/// Terminal session status. Unknown wire values decode to `.done`.
public enum AIETerminalStatus: String, AIELenientEnum {
    case done
    case running
    case error
}

/// Test case status. Unknown wire values decode to `.skipped`.
public enum AIETestStatus: String, AIELenientEnum {
    case skipped
    case passed
    case failed
    case running
}
