import XCTest
import AIUXElements

final class AIEDataTests: XCTestCase {
    /// `design/fixtures/elements`, found relative to this file (Tests/AIUXElementsTests).
    private static var fixturesDirectory: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // AIUXElementsTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // swiftui
            .deletingLastPathComponent() // renderers
            .deletingLastPathComponent() // repo root
            .appendingPathComponent("design/fixtures/elements", isDirectory: true)
    }

    func testFixtureCasesDecodeIntoMatchingTypes() throws {
        let dir = Self.fixturesDirectory
        let files = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil))?
            .filter { $0.pathExtension == "json" }
            .sorted { $0.path < $1.path } ?? []
        guard !files.isEmpty else {
            throw XCTSkip("No fixtures in \(dir.path)")
        }

        for file in files {
            let element = file.deletingPathExtension().lastPathComponent
            let root = try JSONSerialization.jsonObject(with: try Data(contentsOf: file))
            guard let document = root as? [String: Any], let cases = document["cases"] as? [[String: Any]] else {
                XCTFail("\(element): expected a top-level { \"cases\": [...] } object")
                continue
            }
            XCTAssertFalse(cases.isEmpty, "\(element): no cases")
            for (index, testCase) in cases.enumerated() {
                guard let payload = testCase["data"] else {
                    XCTFail("\(element)[\(index)]: missing data")
                    continue
                }
                do {
                    let json = try JSONSerialization.data(withJSONObject: payload, options: [.fragmentsAllowed])
                    try Self.decode(element: element, json: json)
                } catch {
                    XCTFail("\(element)[\(index)] (\(testCase["name"] ?? "")): \(error)")
                }
            }
        }
    }

    private static func decode(element: String, json: Data) throws {
        let decoder = JSONDecoder()
        switch element {
        case "attachment": _ = try decoder.decode(AIEAttachmentData.self, from: json)
        case "source": _ = try decoder.decode(AIESourceData.self, from: json)
        case "chain-of-thought": _ = try decoder.decode(AIEChainOfThoughtData.self, from: json)
        case "checkpoint": _ = try decoder.decode(AIECheckpointData.self, from: json)
        case "confirmation": _ = try decoder.decode(AIEConfirmationData.self, from: json)
        case "context": _ = try decoder.decode(AIEContextData.self, from: json)
        case "file-tree": _ = try decoder.decode(AIEFileTreeData.self, from: json)
        case "inline-citation": _ = try decoder.decode(AIEInlineCitationData.self, from: json)
        case "message": _ = try decoder.decode(AIEMessageData.self, from: json)
        case "chat-message": _ = try decoder.decode(AIEChatMessageData.self, from: json)
        case "model-selector": _ = try decoder.decode(AIEModelSelectorData.self, from: json)
        case "plan": _ = try decoder.decode(AIEPlanData.self, from: json)
        case "prompt-input": _ = try decoder.decode(AIEPromptInputData.self, from: json)
        case "queue": _ = try decoder.decode(AIEQueueData.self, from: json)
        case "reasoning": _ = try decoder.decode(AIEReasoningData.self, from: json)
        case "sources": _ = try decoder.decode(AIESourcesData.self, from: json)
        case "stack-trace": _ = try decoder.decode(AIEStackTraceData.self, from: json)
        case "subagent": _ = try decoder.decode(AIESubagentData.self, from: json)
        case "suggestion": _ = try decoder.decode(AIESuggestionData.self, from: json)
        case "task": _ = try decoder.decode(AIETaskData.self, from: json)
        case "terminal": _ = try decoder.decode(AIETerminalData.self, from: json)
        case "test-results": _ = try decoder.decode(AIETestResultsData.self, from: json)
        case "tool": _ = try decoder.decode(AIEToolData.self, from: json)
        case "chat": _ = try decoder.decode(AIEChatData.self, from: json)
        case "chat-part": _ = try decoder.decode(AIEChatPartData.self, from: json)
        default:
            throw DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "No type mapped for fixture \(element)"))
        }
    }

    func testUnknownStatusDecodesToFirstCase() throws {
        let json = Data(#"{"id":"1","title":"Step","status":"from-the-future"}"#.utf8)
        let step = try JSONDecoder().decode(AIEPlanStepData.self, from: json)
        XCTAssertEqual(step.status, .pending)
    }

    func testUnknownToolStateDecodesToFirstCase() throws {
        let json = Data(#"{"id":"t1","name":"search","state":"mystery-state"}"#.utf8)
        let tool = try JSONDecoder().decode(AIEToolData.self, from: json)
        XCTAssertEqual(tool.state, .inputStreaming)
    }

    func testKnownToolStateUsesWireValue() throws {
        let json = Data(#"{"id":"t1","name":"search","state":"approval-requested"}"#.utf8)
        let tool = try JSONDecoder().decode(AIEToolData.self, from: json)
        XCTAssertEqual(tool.state, .approvalRequested)
    }

    func testUnknownChatPartTypeDecodesAsUnsupported() throws {
        let json = Data(#"{"type":"hologram","id":"p1","frames":[1,2]}"#.utf8)
        let part = try JSONDecoder().decode(AIEChatPartData.self, from: json)
        XCTAssertEqual(part, .unsupported(type: "hologram"))
    }

    func testChatDataKeepsUnknownPartsInsideMessages() throws {
        let json = Data(#"""
        {"messages":[{"id":"m1","role":"assistant","parts":[{"type":"hologram"},{"type":"text","id":"p2","text":"hi"}]}]}
        """#.utf8)
        let chat = try JSONDecoder().decode(AIEChatData.self, from: json)
        XCTAssertEqual(chat.messages.first?.parts, [.unsupported(type: "hologram"), .text(id: "p2", text: "hi")])
    }

    func testMissingRequiredArrayDecodesAsEmpty() throws {
        let json = Data(#"{"steps":null}"#.utf8)
        let cot = try JSONDecoder().decode(AIEChainOfThoughtData.self, from: json)
        XCTAssertEqual(cot.steps, [])
        let empty = try JSONDecoder().decode(AIEChainOfThoughtData.self, from: Data("{}".utf8))
        XCTAssertEqual(empty.steps, [])
    }

    func testChatPartRoundTrip() throws {
        let parts: [AIEChatPartData] = [
            .text(id: "p1", text: "Hello"),
            .reasoning(id: "p2", data: AIEReasoningData(text: "Thinking", durationMs: 120)),
            .tool(AIEToolData(id: "t1", name: "run_tests", state: .outputAvailable, output: .number(3))),
            .checkpoint(AIECheckpointData(id: "c1", label: "Saved")),
            .unsupported(type: "hologram"),
        ]
        let data = try JSONEncoder().encode(parts)
        let decoded = try JSONDecoder().decode([AIEChatPartData].self, from: data)
        XCTAssertEqual(decoded, parts)
    }
}
