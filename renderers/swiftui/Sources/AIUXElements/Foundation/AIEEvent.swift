import Foundation

/// A JSON value, used for event payloads and free-form tool input/output.
public enum AIEJSONValue: Codable, Hashable, Sendable {
    case null
    case bool(Bool)
    case number(Double)
    case string(String)
    case array([AIEJSONValue])
    case object([String: AIEJSONValue])

    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null }
        else if let v = try? c.decode(Bool.self) { self = .bool(v) }
        else if let v = try? c.decode(Double.self) { self = .number(v) }
        else if let v = try? c.decode(String.self) { self = .string(v) }
        else if let v = try? c.decode([AIEJSONValue].self) { self = .array(v) }
        else { self = .object(try c.decode([String: AIEJSONValue].self)) }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .null: try c.encodeNil()
        case .bool(let v): try c.encode(v)
        case .number(let v): try c.encode(v)
        case .string(let v): try c.encode(v)
        case .array(let v): try c.encode(v)
        case .object(let v): try c.encode(v)
        }
    }

    /// Pretty-printed JSON, or the raw text for a string value.
    public var displayString: String {
        if case .string(let v) = self { return v }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        guard let data = try? encoder.encode(self) else { return "" }
        return String(decoding: data, as: UTF8.self)
    }
}

/// Every interaction leaves an element as an action id plus payload
/// (see `design/actions.json`).
public struct AIEEvent: Codable, Hashable, Sendable {
    public var action: String
    public var payload: [String: AIEJSONValue]

    public init(_ action: String, _ payload: [String: AIEJSONValue] = [:]) {
        self.action = action
        self.payload = payload
    }
}

public typealias AIEEventHandler = (AIEEvent) -> Void
