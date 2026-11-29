import AIUXSwiftUI
import Foundation

// MARK: - Live demo script
//
// The Swift model of `design/fixtures/demo/scenario.json`; the format and the
// player rules are in the README beside it. `ScriptPlayer` plays it.

/// A script of protocol events for the live demo.
public struct DemoScript: Decodable, Equatable, Sendable {
    public var title: String
    public var intro: [DemoStep]
    public var turns: [DemoTurn]

    public init(title: String, intro: [DemoStep] = [], turns: [DemoTurn]) {
        self.title = title
        self.intro = intro
        self.turns = turns
    }

    private enum CodingKeys: String, CodingKey {
        case title, intro, turns
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        title = try c.decode(String.self, forKey: .title)
        intro = try c.decodeIfPresent([DemoStep].self, forKey: .intro) ?? []
        turns = try c.decode([DemoTurn].self, forKey: .turns)
    }

    public static func decode(_ data: Data) throws -> DemoScript {
        try JSONDecoder().decode(DemoScript.self, from: data)
    }

    /// The turn that sent text plays: the one whose prompt matches exactly,
    /// otherwise the one after `lastPlayed`, wrapping around.
    public func turnIndex(for text: String, after lastPlayed: Int?) -> Int? {
        guard !turns.isEmpty else { return nil }
        if let match = turns.firstIndex(where: { $0.prompt == text }) { return match }
        return lastPlayed.map { ($0 + 1) % turns.count } ?? 0
    }

    /// `demo/scenario.json` from the bundle. Without one, or with one that
    /// does not decode, the stand-in plays and `problem` says why.
    public static func bundled(in bundle: Bundle = .main) -> (script: DemoScript, problem: String?) {
        guard let url = bundle.url(forResource: "scenario", withExtension: "json", subdirectory: "demo")
        else { return (.standIn, "scenario.json is not in the app bundle; playing the stand-in script") }
        do {
            return (try decode(Data(contentsOf: url)), nil)
        } catch {
            return (.standIn, "scenario.json did not decode: \(error)")
        }
    }

    /// A very small script for builds without `scenario.json`.
    public static let standIn: DemoScript = {
        // A literal checked by the tests.
        try! decode(Data(standInJSON.utf8))
    }()

    static let standInJSON = #"""
    {
      "title": "AIUX live demo",
      "intro": [
        {"type": "message.created", "payload": {"message": {"id": "intro", "role": "assistant", "status": "complete"}}},
        {"type": "part.added", "payload": {"messageId": "intro", "part": {"id": "intro-text", "type": "text", "text": "Pick a prompt to start."}}},
        {"type": "part.added", "payload": {"messageId": "intro", "part": {"id": "intro-next", "type": "suggestions", "items": [
          {"id": "publish", "label": "Publish the report", "prompt": "Publish the report"}
        ]}}}
      ],
      "turns": [
        {
          "id": "publish",
          "label": "Publish the report",
          "prompt": "Publish the report",
          "steps": [
            {"delayMs": 200, "type": "message.created", "payload": {"message": {"id": "a-{n}", "role": "assistant", "status": "streaming"}}},
            {"type": "part.added", "payload": {"messageId": "a-{n}", "part": {"id": "t-{n}", "type": "text", "text": ""}}},
            {"delayMs": 100, "stream": {"messageId": "a-{n}", "partId": "t-{n}", "text": "You asked: {prompt}. I need your approval first.", "chunkChars": 6, "everyMs": 30}},
            {"delayMs": 200, "type": "part.added", "payload": {"messageId": "a-{n}", "part": {"id": "p-{n}", "type": "approval", "approvalId": "ap-{n}"}}},
            {"type": "approval.requested", "payload": {"approval": {"id": "ap-{n}", "prompt": "Publish the report?", "status": "requested"}}}
          ],
          "onApprove": [
            {"delayMs": 200, "type": "part.added", "payload": {"messageId": "a-{n}", "part": {"id": "r-{n}", "type": "text", "text": "Published."}}},
            {"type": "message.updated", "payload": {"messageId": "a-{n}", "status": "complete"}},
            {"type": "run.completed", "payload": {"runId": "run-{n}"}}
          ],
          "onReject": [
            {"delayMs": 200, "type": "part.added", "payload": {"messageId": "a-{n}", "part": {"id": "r-{n}", "type": "text", "text": "Left unpublished."}}},
            {"type": "message.updated", "payload": {"messageId": "a-{n}", "status": "complete"}},
            {"type": "run.completed", "payload": {"runId": "run-{n}"}}
          ]
        }
      ]
    }
    """#
}

/// One prompt and the events that answer it.
public struct DemoTurn: Decodable, Equatable, Sendable {
    public var id: String
    public var label: String
    public var prompt: String
    public var steps: [DemoStep]
    public var onApprove: [DemoStep]?
    public var onReject: [DemoStep]?

    /// `steps` ends at an approval, and the decision picks what follows.
    public var branches: Bool { onApprove != nil && onReject != nil }
}

/// One scripted step: an event, or a text stream that expands into deltas.
public struct DemoStep: Decodable, Equatable, Sendable {
    public struct Stream: Decodable, Equatable, Sendable {
        public var messageId: String
        public var partId: String
        public var text: String
        public var chunkChars: Int
        public var everyMs: Int
    }

    public enum Kind: Equatable, Sendable {
        case event(type: String, payload: [String: AIUXJSONValue])
        case stream(Stream)
    }

    public var delayMs: Int
    public var kind: Kind

    private enum CodingKeys: String, CodingKey {
        case delayMs, type, payload, stream
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        delayMs = try c.decodeIfPresent(Int.self, forKey: .delayMs) ?? 0
        if let stream = try c.decodeIfPresent(Stream.self, forKey: .stream) {
            kind = .stream(stream)
        } else {
            kind = .event(
                type: try c.decode(String.self, forKey: .type),
                payload: try c.decodeIfPresent([String: AIUXJSONValue].self, forKey: .payload) ?? [:]
            )
        }
    }

    /// The events this step sends for turn `n`, with `{n}` and `{prompt}`
    /// replaced in every string.
    public func events(turn n: Int, prompt: String) -> [DemoTimedEvent] {
        func fill(_ text: String) -> String {
            // `{n}` first, so the reader's own text is never rewritten.
            text.replacingOccurrences(of: "{n}", with: String(n))
                .replacingOccurrences(of: "{prompt}", with: prompt)
        }
        switch kind {
        case .event(let type, let payload):
            return [DemoTimedEvent(
                delayMs: delayMs, type: fill(type), payload: payload.mapValues { $0.mappingStrings(fill) }
            )]
        case .stream(let stream):
            return Self.chunks(of: fill(stream.text), size: stream.chunkChars).enumerated().map { index, chunk in
                DemoTimedEvent(
                    delayMs: index == 0 ? delayMs : stream.everyMs,
                    type: "text.delta",
                    payload: [
                        "messageId": .string(fill(stream.messageId)),
                        "partId": .string(fill(stream.partId)),
                        "delta": .string(chunk),
                    ]
                )
            }
        }
    }

    /// `text` in pieces of at most `size` characters, never splitting one.
    static func chunks(of text: String, size: Int) -> [String] {
        let size = max(1, size)
        var chunks: [String] = []
        var start = text.startIndex
        while start < text.endIndex {
            let end = text.index(start, offsetBy: size, limitedBy: text.endIndex) ?? text.endIndex
            chunks.append(String(text[start..<end]))
            start = end
        }
        return chunks
    }
}

/// An event ready to be stamped, and how long to wait before sending it.
public struct DemoTimedEvent: Equatable, Sendable {
    public var delayMs: Int
    public var type: String
    public var payload: [String: AIUXJSONValue]
}

private extension AIUXJSONValue {
    func mappingStrings(_ transform: (String) -> String) -> AIUXJSONValue {
        switch self {
        case .string(let text): .string(transform(text))
        case .array(let items): .array(items.map { $0.mappingStrings(transform) })
        case .object(let fields): .object(fields.mapValues { $0.mappingStrings(transform) })
        default: self
        }
    }
}
