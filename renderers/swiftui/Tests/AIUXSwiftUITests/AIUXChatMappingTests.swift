import SwiftUI
import XCTest
import AIUXElements
@testable import AIUXSwiftUI

/// The pure snapshot -> element data mapping, every protocol part kind. Mirrors
/// `renderers/web/test/mapping.test.ts`.
final class AIUXChatMappingTests: XCTestCase {

    // MARK: Helpers

    private func decode(_ json: String) throws -> AIUXSnapshot {
        try JSONDecoder().decode(AIUXSnapshot.self, from: Data(json.utf8))
    }

    /// One complete assistant message `m1` holding `parts`, plus other snapshot keys.
    private func snapshot(_ parts: String, extra: String = "") throws -> AIUXSnapshot {
        try decode("""
        {"messages":[{"id":"m1","role":"assistant","status":"complete","parts":[\(parts)]}]
        \(extra.isEmpty ? "" : ",\(extra)")}
        """)
    }

    private func map(_ parts: String, extra: String = "") throws -> AIUXChatModel {
        AIUXChatMapping.chatModel(from: try snapshot(parts, extra: extra))
    }

    private func parts(_ json: String, extra: String = "") throws -> [AIEChatPartData] {
        try XCTUnwrap(map(json, extra: extra).chat.messages.first?.parts)
    }

    private let toolRef = #"{"id":"p1","type":"tool","toolId":"t1"}"#

    private func tool(_ status: String, _ rest: String = "") -> String {
        #""tools":[{"id":"t1","name":"search","status":"\#(status)"\#(rest)}]"#
    }

    private func approval(_ status: String, _ rest: String = "") -> String {
        #""approvals":[{"id":"a1","toolId":"t1","prompt":"Run search?","status":"\#(status)"\#(rest)}]"#
    }

    // MARK: Stopped replies

    func testStoppedRepliesKeepNothingSpinning() throws {
        let running = #""items":[{"id":"a","title":"A","status":"running"}]"#
        let list = """
        {"id":"r","type":"reasoning","state":"streaming","text":"Hmm"},
        {"id":"cot","type":"steps","variant":"chainOfThought","status":"running",\(running)},
        {"id":"plan","type":"steps","variant":"plan",\(running)},
        {"id":"task","type":"steps","variant":"task","status":"running",\(running)},
        {"id":"queue","type":"steps","variant":"queue",\(running)},
        {"id":"sub","type":"steps","variant":"subagent","status":"running",\(running)},
        {"id":"term","type":"terminal","command":"ls","output":"","status":"running"},
        {"id":"tests","type":"testResults","suites":[{"name":"s","tests":[{"name":"t","status":"running"}]}]},
        {"id":"p","type":"tool","toolId":"t1"}
        """
        let entities = tool("running", #","input":{"q":1},"progress":{"current":1,"total":2}"#)
            + "," + approval("approved")
        for status in ["cancelled", "failed"] {
            // Another reply is already running.
            let model = AIUXChatMapping.chatModel(from: try decode("""
            {"messages":[{"id":"m1","role":"assistant","status":"\(status)","parts":[\(list)]}],
             "activeRunId":"r2",\(entities)}
            """))
            let parts = try XCTUnwrap(model.chat.messages.first?.parts)
            for part in parts {
                switch part {
                case .reasoning(_, let data):
                    XCTAssertEqual(data.streaming, false)
                case .chainOfThought(_, let data):
                    XCTAssertEqual(data.running, false)
                    XCTAssertEqual(data.steps.map(\.status), [.pending])
                case .plan(_, let data):
                    XCTAssertEqual(data.streaming, false)
                    XCTAssertEqual(data.steps.map(\.status), [.pending])
                case .task(_, let data):
                    XCTAssertEqual(data.status, .pending)
                    XCTAssertEqual(data.items.map(\.status), [.pending])
                case .queue(_, let data):
                    XCTAssertEqual(data.streaming, false)
                    XCTAssertEqual(data.items.map(\.status), [.pending])
                case .subagent(_, let data):
                    XCTAssertEqual(data.status, .pending)
                    XCTAssertEqual(data.calls?.map(\.status), [.pending])
                case .terminal(_, let data):
                    XCTAssertEqual(data.status, .error)
                case .testResults(_, let data):
                    XCTAssertEqual(data.suites.flatMap(\.tests).map(\.status), [.skipped])
                case .tool(let data):
                    XCTAssertEqual(data.state, .inputAvailable)
                    XCTAssertEqual(data.streaming, false)
                default:
                    XCTFail("unexpected \(part)")
                }
            }
            // Nine parts: no meter follows the stopped call.
            XCTAssertEqual(parts.count, 9)
        }
    }

    // MARK: Text-like

    func testTextAndMarkdownBecomeText() throws {
        let result = try parts("""
        {"id":"p1","type":"text","text":"plain"},
        {"id":"p2","type":"markdown","markdown":"**bold**"}
        """)
        XCTAssertEqual(result, [.text(id: "p1", text: "plain"), .text(id: "p2", text: "**bold**")])
    }

    func testCodeIsFencedLongerThanAnyFenceInside() throws {
        let result = try parts("""
        {"id":"p1","type":"code","code":"a ``` b\\n","language":"md"},
        {"id":"p2","type":"code","code":"x"},
        {"id":"p3","type":"code","code":"y\\r\\n"}
        """)
        XCTAssertEqual(result, [
            .text(id: "p1", text: "````md\na ``` b\n````"),
            .text(id: "p2", text: "```\nx\n```"),
            .text(id: "p3", text: "```\ny\r\n```"),
        ])
    }

    // MARK: Attachments

    func testImageAndAttachmentBecomeMessageAttachments() throws {
        let message = try XCTUnwrap(map("""
        {"id":"p1","type":"image","attachment":{"name":"a.png","uri":"https://x.test/a.png"}},
        {"id":"p2","type":"attachment","attachment":{"id":"f1","name":"r.pdf",
          "mimeType":"application/pdf","uri":"aiux://files/r","sizeBytes":10,
          "state":"uploading","progress":0.5}}
        """).chat.messages.first)
        XCTAssertEqual(message.parts, [])
        XCTAssertEqual(message.attachments, [
            AIEAttachmentData(id: "p1", name: "a.png", mediaType: "image/*", url: "https://x.test/a.png"),
            AIEAttachmentData(
                id: "f1", name: "r.pdf", mediaType: "application/pdf", url: "aiux://files/r",
                sizeBytes: 10, state: .uploading, progress: 0.5
            ),
        ])
    }

    func testUnsafeAndRefusedURLsAreDropped() throws {
        let source = try snapshot("""
        {"id":"p1","type":"image","attachment":{"uri":"javascript:alert(1)"}},
        {"id":"p2","type":"attachment","attachment":{"uri":"data:text/html,x","state":"error","errorText":"nope"}},
        {"id":"p3","type":"image","attachment":{"uri":"http://x.test/a.png"}},
        {"id":"p4","type":"image","attachment":{"uri":"//x.test/a.png"}},
        {"id":"p5","type":"image","attachment":{"uri":"https://cdn.test/a.png"}}
        """)
        let attachments = try XCTUnwrap(
            AIUXChatMapping.chatModel(from: source).chat.messages.first?.attachments
        )
        XCTAssertEqual(attachments.map(\.url), [nil, nil, nil, nil, "https://cdn.test/a.png"])
        XCTAssertEqual(attachments[1].name, "Attachment")
        XCTAssertEqual(attachments[1].errorText, "nope")

        let strict = AIUXChatMappingOptions(allowsImageURL: { _ in false })
        let refused = AIUXChatMapping.chatModel(from: source, options: strict)
        XCTAssertEqual(refused.chat.messages.first?.attachments?.compactMap(\.url), [])
    }

    // MARK: Citations

    func testConsecutiveCitationsBecomeOneSourcesPartDedupedByURL() throws {
        let result = try parts("""
        {"id":"t","type":"markdown","markdown":"See [1](aiux-cite:c2) and [2](aiux-cite:c3)."},
        {"id":"p1","type":"citation","citation":{"id":"c 1","uri":"https://a.test","snippet":"q"}},
        {"id":"p2","type":"citation","citation":{"id":"c2","uri":"https://a.test"}},
        {"id":"p3","type":"citation","citation":{"id":"c3","uri":"javascript:x","source":"Manual"}},
        {"id":"p4","type":"citation","citation":{"source":"Handbook"}},
        {"id":"s","type":"status","text":"ok"},
        {"id":"p5","type":"citation","citation":{"id":"c5","uri":"https://a.test","title":"A"}}
        """)
        XCTAssertEqual(result.count, 4)
        XCTAssertEqual(result[0], .text(id: "t", text: "See [1](aiux-cite:c%201) and [2](aiux-cite:c3)."))
        XCTAssertEqual(result[1], .sources(id: "p1", data: AIESourcesData(sources: [
            AIESourceData(id: "c 1", url: "https://a.test", quote: "q"),
            AIESourceData(id: "c3", url: "", title: "Manual"),
            AIESourceData(id: "p4", url: "", title: "Handbook"),
        ])))
        XCTAssertEqual(result[3], .sources(id: "p5", data: AIESourcesData(sources: [
            AIESourceData(id: "c5", url: "https://a.test", title: "A"),
        ])))
    }

    // MARK: 0.2 parts

    func testReasoningStreamingFollowsState() throws {
        let result = try parts("""
        {"id":"p1","type":"reasoning","text":"hm","state":"streaming"},
        {"id":"p2","type":"reasoning","text":"done","state":"done","durationMs":1200},
        {"id":"p3","type":"reasoning","text":""}
        """)
        XCTAssertEqual(result, [
            .reasoning(id: "p1", data: AIEReasoningData(text: "hm", streaming: true)),
            .reasoning(id: "p2", data: AIEReasoningData(text: "done", streaming: false, durationMs: 1200)),
            .reasoning(id: "p3", data: AIEReasoningData(text: "", streaming: false)),
        ])
    }

    func testChainOfThoughtFlattensNestedSteps() throws {
        let result = try parts("""
        {"id":"p","type":"steps","variant":"chainOfThought","items":[
          {"id":"a","title":"A","status":"complete","results":["docs.rs"],
           "items":[{"id":"b","title":"B","status":"running","detail":"d"}]}]}
        """)
        XCTAssertEqual(result, [.chainOfThought(id: "p", data: AIEChainOfThoughtData(
            steps: [
                AIEChainOfThoughtStepData(id: "a", title: "A", status: .complete, results: ["docs.rs"]),
                AIEChainOfThoughtStepData(id: "b", title: "B", status: .running, detail: "d"),
            ],
            running: true
        ))])
    }

    func testPlanAndItsDefaults() throws {
        let result = try parts("""
        {"id":"p","type":"steps","variant":"plan","title":"Ship","description":"Two","status":"running",
         "items":[{"id":"a","title":"A","status":"complete","detail":"d"}]},
        {"id":"q","type":"steps","variant":"plan","items":[]}
        """)
        XCTAssertEqual(result, [
            .plan(id: "p", data: AIEPlanData(
                title: "Ship", description: "Two", streaming: true,
                steps: [AIEPlanStepData(id: "a", title: "A", status: .complete, detail: "d")]
            )),
            .plan(id: "q", data: AIEPlanData(title: "Plan", streaming: false)),
        ])
    }

    func testTaskDerivesStatusAndIcons() throws {
        let result = try parts("""
        {"id":"p","type":"steps","variant":"task","items":[
          {"id":"a","title":"A","status":"complete","icon":"search","files":["x.rs"]},
          {"id":"b","title":"B","status":"error","icon":"rocket"}]}
        """)
        XCTAssertEqual(result, [.task(id: "p", data: AIETaskData(
            title: "Task", status: .error, items: [
                AIETaskItemData(id: "a", title: "A", status: .complete, icon: .search, files: ["x.rs"]),
                AIETaskItemData(id: "b", title: "B", status: .error, icon: .noIcon),
            ]
        ))])
    }

    func testQueueMapsStatusAndWritesFailureOut() throws {
        let queue = """
        {"id":"p","type":"steps","variant":"queue","items":[
          {"id":"a","title":"A","status":"running"},
          {"id":"b","title":"B","status":"complete"},
          {"id":"c","title":"C","status":"error","detail":"boom"},
          {"id":"d","title":"D","status":"pending"}]}
        """
        let items = [
            AIEQueueItemData(id: "a", title: "A", status: .inProgress),
            AIEQueueItemData(id: "b", title: "B", status: .completed),
            AIEQueueItemData(id: "c", title: "C", status: .pending, description: "Failed: boom"),
            AIEQueueItemData(id: "d", title: "D", status: .pending),
        ]
        XCTAssertEqual(try parts(queue), [.queue(id: "p", data: AIEQueueData(items: items, streaming: true))])
        // A stopped chat wins over a running item.
        XCTAssertEqual(
            try parts(queue, extra: #""runs":[{"id":"r","status":"completed"}]"#),
            [.queue(id: "p", data: AIEQueueData(items: items, streaming: false))]
        )
    }

    func testSubagentNameIsTheTitle() throws {
        let result = try parts("""
        {"id":"p","type":"steps","variant":"subagent","title":"researcher","status":"complete",
         "model":"m","durationMs":48000,"task":"t","tools":["web"],"output":"o",
         "items":[{"id":"a","title":"A","status":"complete"}]},
        {"id":"q","type":"steps","variant":"subagent","items":[]}
        """)
        XCTAssertEqual(result, [
            .subagent(id: "p", data: AIESubagentData(
                name: "researcher", status: .complete, model: "m", durationMs: 48000, task: "t",
                tools: ["web"], calls: [AIESubagentCallData(id: "a", title: "A", status: .complete)],
                output: "o"
            )),
            .subagent(id: "q", data: AIESubagentData(name: "subagent", status: .pending, calls: [])),
        ])
    }

    func testCheckpointSuggestionsAndFileTree() throws {
        let result = try parts("""
        {"id":"c","type":"checkpoint","label":"Before"},
        {"id":"s","type":"suggestions","items":[{"id":"1","label":"Explain","prompt":"Explain it"},{"id":"2","label":"Test"}]},
        {"id":"f","type":"fileTree","selectedPath":"a/b","entries":[{"path":"a/b","kind":"file"},{"path":"a","kind":"folder"}]}
        """)
        XCTAssertEqual(result, [
            .checkpoint(AIECheckpointData(id: "c", label: "Before")),
            .suggestion(id: "s", data: AIESuggestionData(suggestions: [
                AIESuggestionItemData(id: "1", label: "Explain", prompt: "Explain it"),
                AIESuggestionItemData(id: "2", label: "Test"),
            ])),
            .fileTree(id: "f", data: AIEFileTreeData(
                entries: [
                    AIEFileTreeEntryData(path: "a/b", kind: .file),
                    AIEFileTreeEntryData(path: "a", kind: .folder),
                ],
                selectedPath: "a/b"
            )),
        ])
    }

    func testStackTraceTerminalAndTestResults() throws {
        let result = try parts("""
        {"id":"s","type":"stackTrace","errorType":"TypeError","message":"bad","raw":"r",
         "frames":[{"functionName":"f","file":"a.ts","line":1,"column":2,"internal":true}]},
        {"id":"t","type":"terminal","command":"ls","output":"x","status":"error","exitCode":2},
        {"id":"r","type":"testResults","durationMs":5,"suites":[{"name":"a","tests":[
          {"name":"t","status":"failed","durationMs":1,"errorMessage":"m","errorStack":"s"}]}]}
        """)
        XCTAssertEqual(result, [
            .stackTrace(id: "s", data: AIEStackTraceData(
                errorType: "TypeError", message: "bad",
                frames: [AIEStackFrameData(functionName: "f", file: "a.ts", line: 1, column: 2, isInternal: true)],
                raw: "r"
            )),
            .terminal(id: "t", data: AIETerminalData(command: "ls", output: "x", status: .error, exitCode: 2)),
            .testResults(id: "r", data: AIETestResultsData(
                suites: [AIETestSuiteData(name: "a", tests: [
                    AIETestCaseData(name: "t", status: .failed, durationMs: 1, errorMessage: "m", errorStack: "s"),
                ])],
                durationMs: 5
            )),
        ])
    }

    // MARK: Tools and approvals

    private func toolData(_ parts: String, extra: String) throws -> AIEToolData {
        let mapped = try self.parts(parts, extra: extra)
        return try XCTUnwrap(mapped.compactMap { if case .tool(let data) = $0 { data } else { nil } }.first)
    }

    func testToolStates() throws {
        let cases: [(extra: String, state: AIEToolState)] = [
            (tool("running"), .inputStreaming),
            (tool("running", #","input":null"#), .inputStreaming),
            (tool("running", #","input":{"q":1}"#), .inputAvailable),
            (tool("completed"), .outputAvailable),
            (tool("failed"), .outputError),
            (tool("running") + "," + approval("requested"), .approvalRequested),
            (tool("running") + "," + approval("rejected"), .outputDenied),
            (tool("running") + "," + approval("expired"), .outputDenied),
            (tool("running") + "," + approval("approved"), .approvalResponded),
            (tool("completed") + "," + approval("approved"), .outputAvailable),
            (tool("failed") + "," + approval("executed"), .outputError),
        ]
        for (extra, state) in cases {
            let result = try parts(toolRef, extra: extra)
            guard case .tool(let data)? = result.first else { return XCTFail("no tool for \(extra)") }
            XCTAssertEqual(data.state, state, extra)
            XCTAssertEqual(result.count, 1)
        }
    }

    func testToolCarriesPayloadsApprovalAndStreaming() throws {
        let data = try toolData(toolRef, extra: [
            tool("running", #","input":{"q":"x","n":9007199254740993},"result":[1],"error":{"code":"E","message":"boom"}"#),
            approval("requested", #","description":"Reads files","action":{"id":"fs.read"},"expiresAt":"soon""#),
            #""activeRunId":"r""#,
        ].joined(separator: ","))
        XCTAssertEqual(data.input, .object(["q": .string("x"), "n": .string("9007199254740993")]))
        XCTAssertEqual(data.output, .array([.number(1)]))
        XCTAssertEqual(data.errorText, "boom")
        XCTAssertEqual(data.streaming, true)
        XCTAssertEqual(data.approval, AIEToolApprovalData(
            id: "a1", title: "Run search?",
            description: "Reads files · Runs fs.read on approval · Expires soon"
        ))
    }

    func testRunningToolProgressFollowsTheToolAsANativePart() throws {
        let model = try map(toolRef + "," + toolRef.replacingOccurrences(of: "p1", with: "p2"),
                            extra: tool("running", #","progress":{"current":1,"total":2}"#))
        let result = try XCTUnwrap(model.chat.messages.first?.parts)
        XCTAssertEqual(result.count, 2, "a tool is drawn once")
        let native = try XCTUnwrap(model.nativePart(for: result[1]))
        XCTAssertEqual(native.kind, "progress")
        XCTAssertEqual(native.id, "t1-progress")

        let waiting = try parts(toolRef, extra: tool("running", #","progress":{"current":1}"#)
            + "," + approval("requested"))
        XCTAssertEqual(waiting.count, 1)
    }

    func testStandaloneApprovalBecomesConfirmation() throws {
        let ref = #"{"id":"p1","type":"approval","approvalId":"a1"}"#
        let cases: [(String, String, AIEConfirmationState, Bool?)] = [
            ("completed", "requested", .approvalRequested, nil),
            ("completed", "rejected", .outputDenied, false),
            ("completed", "expired", .outputDenied, false),
            ("running", "approved", .approvalResponded, true),
            ("completed", "approved", .outputAvailable, true),
            ("completed", "executed", .outputAvailable, true),
        ]
        for (toolStatus, status, state, approved) in cases {
            // Referenced without its tool, the approval stays where it was put.
            let result = try parts(ref, extra: tool(toolStatus) + "," + approval(status))
            let label = status == "expired" ? "Expired" : nil
            XCTAssertEqual(result, [.confirmation(AIEConfirmationData(
                id: "a1", title: "Run search?", state: state, approved: approved, resolvedLabel: label,
                toolName: status == "requested" ? "search" : nil
            ))], status)
        }
    }

    func testPendingApprovalNamesTheToolAndShowsItsInput() throws {
        let ref = #"{"id":"p1","type":"approval","approvalId":"a1"}"#
        let input = AIEJSONValue.object(["q": .string("x")])
        let standalone = try parts(ref, extra: tool("running", #","input":{"q":"x"}"#)
            + "," + approval("requested"))
        guard case .confirmation(let data)? = standalone.first else { return XCTFail("\(standalone)") }
        XCTAssertEqual(data.toolName, "search")
        XCTAssertEqual(data.input, input)

        let action = #","action":{"id":"fs.delete","payload":{"q":"x"}}"#
        let folded = try toolData(toolRef, extra: tool("running") + "," + approval("requested", action))
        XCTAssertEqual(folded.state, .approvalRequested)
        XCTAssertEqual(folded.input, input, "without tool input, the action's payload is shown")

        let alone = try parts(ref, extra:
            #""approvals":[{"id":"a1","prompt":"Delete?","status":"requested"\#(action)}]"#)
        guard case .confirmation(let bare)? = alone.first else { return XCTFail("\(alone)") }
        XCTAssertNil(bare.toolName)
        XCTAssertEqual(bare.input, input)
        XCTAssertEqual(bare.description, "Runs fs.delete on approval")
    }

    func testToolsAndApprovalsGetOneRowPerSnapshot() throws {
        let refs = #"[{"id":"p1","type":"tool","toolId":"t1"},{"id":"p2","type":"approval","approvalId":"a9"}]"#
        let model = AIUXChatMapping.chatModel(from: try decode("""
        {"messages":[{"id":"m1","role":"assistant","parts":\(refs)},
                     {"id":"m2","role":"assistant","parts":\(refs)}],
         "tools":[{"id":"t1","name":"search","status":"completed"},
                  {"id":"t2","name":"read","status":"completed"},
                  {"id":"t2","name":"read","status":"completed"}],
         "approvals":[{"id":"a9","prompt":"ok?","status":"requested"},
                      {"id":"a8","prompt":"go?","status":"requested"},
                      {"id":"a8","prompt":"go?","status":"requested"}]}
        """))
        XCTAssertEqual(model.chat.messages.map { $0.parts?.count }, [2, 0])
        XCTAssertEqual(model.activity.map(\.aiuxKey), ["tool:t2", "confirmation:a8"])
    }

    func testOnlyAssistantMarkdownAndCodeAreFormatted() throws {
        let body = """
        [{"id":"t","type":"text","text":"**a**"},
         {"id":"md","type":"markdown","markdown":"**b** [1](aiux-cite:c2)"},
         {"id":"c","type":"code","code":"x"}]
        """
        let model = AIUXChatMapping.chatModel(from: try decode("""
        {"messages":[{"id":"a","role":"assistant","parts":\(body)},
                     {"id":"u","role":"user","parts":\(body)},
                     {"id":"s","role":"system","parts":\(body)},
                     {"id":"o","role":"tool","parts":\(body)}]}
        """))
        for message in model.chat.messages {
            XCTAssertTrue(message.isLiteral(textPartID: "t"), message.id)
            XCTAssertEqual(message.isLiteral(textPartID: "md"), message.id != "a", message.id)
            XCTAssertFalse(message.isLiteral(textPartID: "c"), message.id)
        }
    }

    func testFractionalNumbersDoNotDropParts() throws {
        let result = try parts("""
        {"id":"r","type":"reasoning","text":"why","durationMs":1200.6},
        {"id":"x","type":"terminal","output":"","exitCode":1.0000001},
        {"id":"s","type":"stackTrace","message":"m","frames":[{"line":3.5,"column":2.2}]},
        {"id":"v","type":"testResults","durationMs":9.9,
         "suites":[{"name":"s","tests":[{"name":"t","status":"passed","durationMs":0.4}]}]},
        {"id":"a","type":"steps","variant":"subagent","durationMs":10.5,"items":[]}
        """, extra: """
        "runs":[{"id":"r","status":"completed","usage":{"inputTokens":1.5,"maxTokens":100.2}}]
        """)
        XCTAssertEqual(result.count, 6)
        guard case .reasoning(_, let reasoning) = result[0], case .terminal(_, let terminal) = result[1],
              case .context(_, let context) = result[5]
        else { return XCTFail("\(result)") }
        XCTAssertEqual(reasoning.durationMs, 1201)
        XCTAssertEqual(terminal.exitCode, 1)
        XCTAssertEqual([context.inputTokens, context.maxTokens], [2, 100])
    }

    func testFoldedApprovalIsNotDrawnTwiceAndPendingWins() throws {
        let model = try map(
            toolRef + #",{"id":"p2","type":"approval","approvalId":"a2"}"#,
            extra: tool("running") + """
            ,"approvals":[
              {"id":"a1","toolId":"t1","prompt":"old","status":"requested"},
              {"id":"a2","toolId":"t1","prompt":"new","status":"approved"}]
            """
        )
        let result = try XCTUnwrap(model.chat.messages.first?.parts)
        guard result.count == 2, case .tool(let data) = result[0], case .confirmation = result[1] else {
            return XCTFail("unexpected \(result)")
        }
        XCTAssertEqual(data.approval?.id, "a1")
    }

    // MARK: Native parts

    func testKindsWithoutAnElementStayInPlaceAsNativeParts() throws {
        let model = try map("""
        {"id":"p1","type":"artifact","artifactId":"ar"},
        {"id":"p2","type":"status","text":"Working"},
        {"id":"p3","type":"progress","progress":{}},
        {"id":"p4","type":"surface","surfaceId":"sf"},
        {"id":"p5","type":"error","error":{"code":"E","message":"boom"}},
        {"id":"p6","type":"hologram"},
        {"id":"p7","type":"steps","variant":"gantt","items":[]},
        {"id":"p8","type":"tool","toolId":"missing"},
        {"id":"p9","type":"approval","approvalId":"missing"}
        """)
        let result = try XCTUnwrap(model.chat.messages.first?.parts)
        XCTAssertEqual(result.compactMap { model.nativePart(for: $0)?.id }, (1...9).map { "p\($0)" })
        XCTAssertEqual(
            result.compactMap { model.nativePart(for: $0)?.kind },
            ["artifact", "status", "progress", "surface", "error", "hologram", "steps", "tool", "approval"]
        )
    }

    // MARK: Messages

    func testRolesFootersAndSilentFailure() throws {
        let model = AIUXChatMapping.chatModel(from: try decode("""
        {"messages":[
          {"id":"s","role":"system","parts":[]},
          {"id":"t","role":"tool","status":"cancelled","parts":[]},
          {"id":"f","role":"assistant","status":"failed","parts":[]},
          {"id":"e","role":"assistant","status":"failed",
           "parts":[{"id":"p","type":"error","error":{"code":"E","message":"m"}}]},
          {"id":"u","role":"user","status":"streaming","parts":[]}
        ]}
        """))
        let messages = model.chat.messages
        XCTAssertEqual(messages.map(\.role), [.system, .assistant, .assistant, .assistant, .user])
        XCTAssertEqual(messages.map(\.header), ["System", "Tool", nil, nil, nil])
        XCTAssertEqual(messages.map(\.footer), [nil, "Stopped", nil, nil, nil])
        XCTAssertEqual(messages.map(\.errorText), [nil, nil, "Response failed", nil, nil])
        XCTAssertEqual(messages.map(\.streaming), [nil, nil, nil, nil, true])
    }

    // MARK: Snapshot

    func testContextComesFromTheLatestRunWithUsage() throws {
        let runs = """
        "runs":[
          {"id":"r1","status":"completed","usage":{"totalTokens":1,"maxTokens":10}},
          {"id":"r2","status":"completed","usage":{"inputTokens":30,"outputTokens":12,
            "reasoningTokens":3,"cachedTokens":4,"maxTokens":100,"costUsd":0.5,"modelId":"m"}},
          {"id":"r3","status":"completed"}]
        """
        XCTAssertEqual(try parts("", extra: runs), [.context(id: "context-r2", data: AIEContextData(
            usedTokens: 42, maxTokens: 100, inputTokens: 30, outputTokens: 12,
            reasoningTokens: 3, cachedTokens: 4, costUsd: 0.5, modelId: "m"
        ))])
        let noWindow = #""runs":[{"id":"r","status":"completed","usage":{"totalTokens":1}}]"#
        XCTAssertEqual(try parts("", extra: noWindow), [])
    }

    func testStatusAndCapabilities() throws {
        XCTAssertEqual(try map("").chat.status, .ready)
        XCTAssertEqual(try map("", extra: #""activeRunId":"r""#).chat.status, .streaming)
        XCTAssertEqual(try map("", extra: #""runs":[{"id":"r","status":"failed"}]"#).chat.status, .error)
        XCTAssertEqual(try map("").chat.input?.canAttach, true)

        let source = try snapshot("", extra: """
        "session":{"id":"s","capabilities":[{"id":"files.upload","enabled":false}]}
        """)
        XCTAssertEqual(AIUXChatMapping.chatModel(from: source).chat.input?.canAttach, false)
        let override = AIUXChatMappingOptions(capabilities: [AIUXCapability(id: "files.upload")])
        XCTAssertEqual(
            AIUXChatMapping.chatModel(from: source, options: override).chat.input?.canAttach, true
        )
    }

    func testUnreferencedEntitiesBecomeActivity() throws {
        let model = try map("", extra: """
        "tools":[{"id":"t1","name":"search","status":"completed"}],
        "approvals":[{"id":"a9","prompt":"ok?","status":"requested"}],
        "artifacts":[{"id":"ar","kind":"code"}],
        "surfaces":[{"id":"sf","root":{"type":"surface","children":[]}}]
        """)
        XCTAssertEqual(model.activity.count, 4)
        XCTAssertEqual(
            model.activity.compactMap { model.nativePart(for: $0)?.id },
            ["activity-artifact-ar", "activity-surface-sf"]
        )
    }

    // MARK: Presentation

    func testSuggestionsSitAboveTheInput() throws {
        let presentation = AIUXConversationPresentation(model: try map(
            #"{"id":"s","type":"suggestions","items":[{"id":"1","label":"Explain"}]}"#
        ))
        XCTAssertEqual(presentation.suggestions.map(\.id), ["1"])
        XCTAssertTrue(presentation.rows.isEmpty, "nothing else to draw, so no row")
    }

    func testThinkingRowsAndAnchors() throws {
        let waiting = AIUXConversationPresentation(model: AIUXChatMapping.chatModel(from: try decode("""
        {"activeRunId":"r","messages":[{"id":"u","role":"user","parts":[{"id":"p","type":"text","text":"hi"}]}]}
        """)))
        XCTAssertEqual(waiting.rows.map(\.id), [.message("u"), .thinking])
        XCTAssertEqual(waiting.rows.map(\.isAnchor), [true, false])

        let started = AIUXConversationPresentation(model: AIUXChatMapping.chatModel(from: try decode("""
        {"activeRunId":"r","messages":[{"id":"a","role":"assistant","status":"streaming","parts":[]}]}
        """)))
        guard case .message(_, let thinking)? = started.rows.first?.content else {
            return XCTFail("expected the streaming message")
        }
        XCTAssertTrue(thinking)

        XCTAssertTrue(AIUXConversationPresentation(
            model: AIUXChatMapping.chatModel(from: AIUXSnapshot())
        ).isEmpty)
    }

    // MARK: Events

    func testElementEventsBecomeActions() throws {
        let source = try snapshot(
            #"{"id":"p1","type":"attachment","attachment":{"id":"f","name":"r.pdf","uri":"aiux://r"}}"#
        )
        let open = AIUXAction(
            event: AIEEvent("aiux.attachment.open", ["attachmentId": .string("f")]), snapshot: source
        )
        XCTAssertEqual(open.id, AIUXAction.attachmentOpen)
        XCTAssertEqual(open.payload, ["attachmentId": "f", "name": "r.pdf", "uri": "aiux://r"])

        var approvals = AIEToolApprovalState()
        let resolve = AIUXAction(
            event: try XCTUnwrap(approvals.resolve("a1", .rejected)), snapshot: source
        )
        XCTAssertEqual(resolve.id, AIUXAction.approvalResolve)
        XCTAssertEqual(resolve.payload, ["approvalId": "a1", "decision": "rejected"])

        let restore = AIUXAction(
            event: AIECheckpointPresentation(data: AIECheckpointData(id: "c", label: "l")).restoreEvent,
            snapshot: source
        )
        XCTAssertEqual(restore.id, AIUXAction.checkpointRestore)
        XCTAssertEqual(restore.payload, ["checkpointId": "c"])

        let frame = AIUXAction(
            event: AIEEvent("aiux.stacktrace.openFrame", ["line": .number(12)]), snapshot: source
        )
        XCTAssertEqual(frame.payload["line"], .int(12))
    }

    /// The handler views hand to elements reads the host's action environment.
    @MainActor
    func testElementEventHandlerReachesTheHost() throws {
        struct Probe: View {
            private let events = AIUXElementEvents()
            var body: some View {
                events.handler(AIEEvent("aiux.checkpoint.restore", ["checkpointId": .string("c")]))
                return Color.clear.frame(width: 1, height: 1)
            }
        }
        final class Box { var actions: [AIUXAction] = [] }
        let box = Box()
        let renderer = ImageRenderer(content: Probe().onAIUXAction { box.actions.append($0) })
        _ = renderer.cgImage
        XCTAssertEqual(box.actions.first?.id, AIUXAction.checkpointRestore)
    }

    /// A conversation over every expected conformance state lays out.
    @MainActor
    func testConversationRendersConformanceStates() throws {
        final class Backend: AIUXSessionBackend {
            let json: String
            init(_ json: String) { self.json = json }
            func dispatch(eventJson: String) throws -> String { "{}" }
            func dispatchBatch(eventsJson: String) throws -> String { "{}" }
            func snapshot() throws -> String { json }
            func serialize() throws -> String { json }
            func reset() throws {}
        }
        for file in try expectedFiles() {
            let envelope = try JSONSerialization.jsonObject(with: Data(contentsOf: file))
            let state = try XCTUnwrap((envelope as? [String: Any])?["state"] as? [String: Any])
            let json = String(decoding: try JSONSerialization.data(withJSONObject: state), as: UTF8.self)
            let store = AIUXSessionStore(backend: Backend(json))
            XCTAssertNil(store.lastError, file.lastPathComponent)
            let renderer = ImageRenderer(content: AIConversation(store: store).frame(width: 390, height: 800))
            XCTAssertNotNil(renderer.cgImage, file.lastPathComponent)
        }
    }

    // MARK: Theme

    func testDefaultThemeIsTheTokenPalette() {
        let theme = AIUXTheme.default.elementTheme
        for (mapped, token) in [(theme.light, AIEPalette.light), (theme.dark, AIEPalette.dark)] {
            XCTAssertEqual(mapped.background, token.background)
            XCTAssertEqual(mapped.card, token.card)
            XCTAssertEqual(mapped.popover, token.popover)
            XCTAssertEqual(mapped.primary, token.primary)
            XCTAssertEqual(mapped.secondary, token.secondary)
            XCTAssertEqual(mapped.accent, token.accent)
            XCTAssertEqual(mapped.muted, token.muted)
            XCTAssertEqual(mapped.border, token.border)
            XCTAssertEqual(mapped.input, token.input)
            XCTAssertEqual(mapped.ring, token.ring)
        }
    }

    func testThemeRolesDriveTheElementPalette() {
        var theme = AIUXTheme.default
        theme.colors.accent = AIUXColor(.orange)
        theme.colors.userSurface = AIUXColor(.yellow)
        theme.colors.border = AIUXColor(.gray)
        let palette = theme.elementTheme.dark
        XCTAssertEqual(palette.primary, .orange)
        XCTAssertEqual(palette.ring, .orange)
        XCTAssertEqual(palette.muted, .yellow)
        XCTAssertEqual(palette.input, .gray)
    }

    // MARK: Conformance

    private func expectedFiles() throws -> [URL] {
        var root = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { root.deleteLastPathComponent() }
        let directory = root.appendingPathComponent("conformance/expected")
        return try FileManager.default
            .contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "json" }
    }

    /// Every expected state decodes with known part kinds, survives a
    /// round-trip and maps without losing a message.
    func testConformanceExpectedStatesDecodeAndMap() throws {
        let files = try expectedFiles()
        XCTAssertFalse(files.isEmpty)
        var kinds: Set<String> = []
        for file in files {
            let snapshot = try JSONDecoder()
                .decode(AIUXPersistedEnvelope.self, from: Data(contentsOf: file)).snapshot
            for part in snapshot.messages.flatMap(\.parts) {
                if case .unknown = part { XCTFail("\(file.lastPathComponent): unknown \(part.kind)") }
                kinds.insert(part.kind)
                let again = try JSONDecoder().decode(AIUXPart.self, from: JSONEncoder().encode(part))
                XCTAssertEqual(again, part, file.lastPathComponent)
            }
            let model = AIUXChatMapping.chatModel(from: snapshot)
            XCTAssertEqual(model.chat.messages.map(\.id), snapshot.messages.map(\.id))
        }
        for kind in ["reasoning", "steps", "checkpoint", "suggestions", "fileTree", "stackTrace",
                     "terminal", "testResults"] {
            XCTAssertTrue(kinds.contains(kind), "no fixture covers \(kind)")
        }
    }

    func testRunUsageAndAttachmentStateDecode() throws {
        let snapshot = try decode("""
        {"runs":[{"id":"r","status":"completed","usage":{"totalTokens":5,"maxTokens":10}}],
         "messages":[{"id":"m","role":"user","parts":[
           {"id":"p","type":"attachment","attachment":{"state":"processing","progress":0.25}}]}]}
        """)
        XCTAssertEqual(snapshot.runs.first?.usage?.totalTokens, 5)
        guard case .attachment(_, let attachment)? = snapshot.messages.first?.parts.first else {
            return XCTFail("expected an attachment")
        }
        XCTAssertEqual(attachment.state, .processing)
        XCTAssertEqual(attachment.progress, 0.25)
    }
}
