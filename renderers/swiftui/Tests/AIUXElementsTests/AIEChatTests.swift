import SwiftUI
import Testing
@testable import AIUXElements

@Suite struct AIEChatTests {
    private struct Expected {
        var emptyTitle: String?
        var rows: [String] = []
        var anchors: [String] = []
        /// The row that shows "Thinking".
        var thinking: String?
        var status = AIEChatStatus.ready
    }

    private let expected: [String: Expected] = [
        "empty": Expected(emptyTitle: "Start a conversation"),
        "streaming": Expected(rows: ["m1", "m2"], anchors: ["m1"], thinking: "m2", status: .streaming),
        "conversation": Expected(rows: ["m1", "m2"], anchors: ["m1"]),
        "error": Expected(rows: ["m1", "m2"], anchors: ["m1"], status: .error),
        "unicode": Expected(rows: ["m1", "m2"], anchors: ["m1"]),
    ]

    private func cases() throws -> [AIEFixtureCase<AIEChatData>] {
        try AIEFixtures.cases("chat", of: AIEChatData.self)
    }

    private func chat(_ name: String) throws -> AIEChatData {
        try AIEFixtures.data("chat", name, of: AIEChatData.self)
    }

    private let tool = AIEChatPartData.tool(AIEToolData(id: "t", name: "read", state: .outputAvailable))
    private let text = AIEChatPartData.text(id: "x", text: "Done")

    private func reasoning(_ text: String, streaming: Bool? = nil) -> AIEChatPartData {
        .reasoning(id: "r", data: AIEReasoningData(text: text, streaming: streaming))
    }

    // MARK: - Presentation

    @Test func everyFixtureCaseHasAnExpectation() throws {
        #expect(try cases().map(\.name).sorted() == expected.keys.sorted())
    }

    @Test func describesEveryFixtureCase() throws {
        for testCase in try cases() {
            let want = try #require(expected[testCase.name])
            let got = AIEChatPresentation(data: testCase.data)
            #expect(got.empty?.title == want.emptyTitle, "\(testCase.name)")
            #expect(got.rows.map(\.id) == want.rows, "\(testCase.name)")
            #expect(got.rows.filter(\.isAnchor).map(\.id) == want.anchors, "\(testCase.name)")
            #expect(got.rows.first(where: \.showsThinking)?.id == want.thinking, "\(testCase.name)")
            #expect(got.input.status == want.status, "\(testCase.name)")
            #expect(got.suggestions.isEmpty, "\(testCase.name)")
        }
    }

    @Test func emptyStateHasDefaults() {
        let got = AIEChatPresentation(data: AIEChatData())
        #expect(got.empty == AIEChatEmptyState(
            title: "Start a conversation", description: "Send a message to begin."))
        #expect(got.rows.isEmpty)
        #expect(got.input.status == nil)
    }

    @Test(arguments: [AIEChatStatus.submitted, .streaming])
    func waitsOnItsOwnRowBeforeTheReplyStarts(status: AIEChatStatus) {
        let none = AIEChatPresentation(data: AIEChatData(status: status))
        #expect(none.empty == nil)
        #expect(none.rows.map(\.message) == [nil])
        #expect(none.rows.map(\.showsThinking) == [true])

        let asked = AIEChatPresentation(data: AIEChatData(
            messages: [AIEChatMessageData(id: "m1", role: .user, text: "Hi")], status: status))
        #expect(asked.rows.count == 2)
        #expect(asked.rows.last?.message == nil)
        #expect(asked.rows.last?.isAnchor == false)
    }

    @Test func thinkingStopsOnceThereIsSomethingToShow() {
        func thinks(_ message: AIEChatMessageData) -> Bool {
            AIEChatPresentation(data: AIEChatData(messages: [message], status: .streaming))
                .rows.contains(where: \.showsThinking)
        }
        #expect(thinks(AIEChatMessageData(id: "a", role: .assistant, parts: [
            reasoning(""), .unsupported(type: "chart"),
        ])))
        #expect(!thinks(AIEChatMessageData(id: "a", role: .assistant, parts: [reasoning("", streaming: true)])))
        #expect(!thinks(AIEChatMessageData(id: "a", role: .assistant, text: "Hi")))
        #expect(!thinks(AIEChatMessageData(id: "a", role: .assistant, errorText: "Failed")))
    }

    @Test func messagesWithNothingToDrawGetNoRowAndRepeatedIDsStayUnique() {
        let got = AIEChatPresentation(data: AIEChatData(messages: [
            AIEChatMessageData(id: "a", role: .assistant, parts: [.unsupported(type: "chart")]),
            AIEChatMessageData(id: "b", role: .user, text: "One"),
            AIEChatMessageData(id: "b", role: .user, text: "Two"),
        ]))
        #expect(got.rows.map(\.id) == ["b", "b#2"])
    }

    @Test func suggestionsAndInputComeFromTheLatestMessageAndData() {
        let item = AIESuggestionItemData(id: "s", label: "Run tests")
        let suggestion = AIEChatPartData.suggestion(id: "g", data: AIESuggestionData(suggestions: [item]))
        var data = AIEChatData(
            messages: [
                AIEChatMessageData(id: "a", role: .assistant, text: "Ready", parts: [suggestion]),
            ],
            input: AIEPromptInputData(status: .error),
            status: .ready
        )
        #expect(AIEChatPresentation(data: data).suggestions == [item])
        #expect(AIEChatPresentation(data: data).input.status == .error)
        data.messages.append(AIEChatMessageData(id: "u", role: .user, text: "Go"))
        #expect(AIEChatPresentation(data: data).suggestions.isEmpty)
    }

    // MARK: - Message

    @Test func plainTextFollowsThePartsUnlessATextPartExists() {
        let plain = AIEChatMessageData(id: "a", role: .assistant, text: "Hi", parts: [tool])
        #expect(AIEChatMessagePresentation.parts(of: plain)
            == [tool, .text(id: "a-text", text: "Hi")])
        let both = AIEChatMessageData(id: "a", role: .assistant, text: "Hi", parts: [text])
        #expect(AIEChatMessagePresentation.parts(of: both) == [text])
        #expect(AIEChatMessagePresentation.parts(of: AIEChatMessageData(id: "a", role: .user, text: "")).isEmpty)
    }

    @Test func neighbouringTracePartsShareAColumnAndHiddenPartsDoNotSplitIt() {
        let message = AIEChatMessageData(id: "a", role: .assistant, parts: [
            tool,
            .unsupported(type: "chart"),
            reasoning("Why"),
            text,
            .checkpoint(AIECheckpointData(id: "c", label: "Saved")),
            tool,
        ])
        let groups = AIEChatMessagePresentation(message: message).groups
        #expect(groups.map(\.isTrace) == [true, false, false, true])
        #expect(groups.map(\.parts.count) == [2, 1, 1, 1])
        #expect(groups.map(\.id) == ["tool:t", "text:x", "checkpoint:c", "tool:t#2"])
    }

    @Test func emptyPartsAreHidden() {
        let hidden: [AIEChatPartData] = [
            .text(id: "x", text: ""),
            reasoning(" "),
            .sources(id: "s", data: AIESourcesData()),
            .inlineCitation(id: "i", data: AIEInlineCitationData()),
            .queue(id: "q", data: AIEQueueData(items: [])),
            .fileTree(id: "f", data: AIEFileTreeData(entries: [])),
            .suggestion(id: "g", data: AIESuggestionData()),
            .unsupported(type: "chart"),
        ]
        for part in hidden {
            #expect(!part.aieChatIsVisible, "\(part.aieChatKey)")
        }
        #expect(reasoning("", streaming: true).aieChatIsVisible)
    }

    @Test func onlyATrailingTextPartStreams() {
        func streaming(_ parts: [AIEChatPartData], _ on: Bool = true) -> String? {
            AIEChatMessagePresentation(message: AIEChatMessageData(
                id: "a", role: .assistant, parts: parts, streaming: on)).streamingPartID
        }
        #expect(streaming([tool, text, .unsupported(type: "chart")]) == "text:x")
        #expect(streaming([text, tool]) == nil)
        #expect(streaming([text], false) == nil)
    }

    @Test func citationsResolveAgainstSourcesAndCitationParts() {
        func source(_ id: String) -> AIESourceData { AIESourceData(id: id, url: "https://example.com/\(id)") }
        let message = AIEChatMessageData(id: "a", role: .assistant, parts: [
            .sources(id: "s", data: AIESourcesData(sources: [source("a")])),
            text,
            .inlineCitation(id: "i", data: AIEInlineCitationData(sources: [source("b")])),
        ])
        #expect(AIEChatMessagePresentation(message: message).sources.map(\.id) == ["a", "b"])
    }

    @Test func copyTextJoinsEveryTextPart() {
        let message = AIEChatMessageData(id: "a", role: .assistant, parts: [
            text, tool, .text(id: "y", text: "Next"),
        ])
        #expect(AIEChatMessagePresentation(message: message).data.text == "Done\n\nNext")
    }

    @Test func footerAndErrorEventsCarryTheOriginatingMessageID() throws {
        let reply = try #require(try chat("conversation").messages.last)
        let presentation = AIEChatMessagePresentation(message: reply)
        let id: [String: AIEJSONValue] = ["messageId": .string("m2")]
        #expect(presentation.event(for: .retry) == AIEEvent("aiux.message.retry", id))
        #expect(presentation.event(for: .copy) == AIEEvent("aiux.message.copy", id))
        #expect(presentation.event(for: .bad) == AIEEvent(
            "aiux.message.feedback", ["messageId": .string("m2"), "value": .string("bad")]))
        let failed = try #require(try chat("error").messages.last)
        #expect(AIEChatMessagePresentation(message: failed).retryEvent == AIEEvent("aiux.error.retry", id))
    }

    // MARK: - Event targets

    @Test func partEventsCarryTheMessageAndPartIDs() {
        let event = AIEEvent("aiux.link.open", ["url": .string("https://a.test")])
        #expect(event.aieFrom(messageID: "m", partID: "p") == AIEEvent("aiux.link.open", [
            "url": .string("https://a.test"), "messageId": .string("m"), "partId": .string("p"),
        ]))
        #expect(tool.aieChatPartID == "t")
        #expect(text.aieChatPartID == "x")
        #expect(AIEChatPartData.checkpoint(AIECheckpointData(id: "c", label: "l")).aieChatPartID == "c")
        #expect(AIEChatPartData.unsupported(type: "chart").aieChatPartID == nil)
    }

    @Test func suggestionEventsNameThePartThatOfferedThem() {
        func part(_ id: String, _ item: String) -> AIEChatPartData {
            .suggestion(id: id, data: AIESuggestionData(
                suggestions: [AIESuggestionItemData(id: item, label: item)]))
        }
        let message = AIEChatMessageData(
            id: "m", role: .assistant, parts: [part("g1", "a"), part("g2", "b")])
        let event = AIEEvent("aiux.suggestion.select", ["suggestionId": .string("b")])
        #expect(message.aieTaggingSuggestion(event)
            == event.aieFrom(messageID: "m", partID: "g2"))
    }

    @Test func onlyAssistantTextIsMarkdownUnlessTheMessageSaysOtherwise() {
        for role in AIEMessageRole.allCases {
            let message = AIEChatMessageData(id: "m", role: role, text: "**x**")
            #expect(message.isLiteral(textPartID: "m-text") == (role != .assistant))
        }
        let marked = AIEChatMessageData(id: "m", role: .assistant, literalTextParts: ["a"])
        #expect(marked.isLiteral(textPartID: "a"))
        #expect(!marked.isLiteral(textPartID: "b"))
    }

    // MARK: - Rendering

    /// Every element fixture, sent as a chat part.
    private func parts(of type: String) throws -> [(name: String, part: AIEChatPartData)] {
        try AIEFixtures.cases(type, of: [String: AIEJSONValue].self).map { testCase in
            var wire = testCase.data
            wire["type"] = .string(type)
            if wire["id"] == nil { wire["id"] = .string("part") }
            let part = try JSONDecoder().decode(AIEChatPartData.self, from: JSONEncoder().encode(wire))
            return ("\(type): \(testCase.name)", part)
        }
    }

    @MainActor
    @Test(arguments: [
        "reasoning", "tool", "chain-of-thought", "checkpoint", "confirmation", "context", "file-tree",
        "inline-citation", "plan", "queue", "sources", "stack-trace", "subagent", "task", "terminal",
        "test-results",
    ])
    func everyElementFixtureRendersAsAPart(type: String) throws {
        for (name, part) in try parts(of: type) where part.aieChatIsVisible {
            let renderer = ImageRenderer(content: AIEChatPart(part: part).frame(width: 360))
            let image = try #require(renderer.cgImage, "\(name)")
            #expect(image.height >= 16, "\(name)")
        }
    }

    @MainActor
    @Test func unsupportedAndSuggestionPartsRenderNothing() {
        let item = AIESuggestionItemData(id: "s", label: "Run tests")
        for part in [
            AIEChatPartData.unsupported(type: "chart"),
            .suggestion(id: "g", data: AIESuggestionData(suggestions: [item])),
        ] {
            let renderer = ImageRenderer(content: AIEChatPart(part: part))
            #expect((renderer.cgImage?.height ?? 0) <= 1)
        }
    }

    @MainActor
    @Test func everyFixtureMessageRenders() throws {
        for testCase in try cases() {
            for row in AIEChatPresentation(data: testCase.data).rows {
                guard let message = row.message else { continue }
                let view = AIEChatMessage(message: message, thinking: row.showsThinking).frame(width: 360)
                let image = try #require(ImageRenderer(content: view).cgImage, "\(testCase.name) \(row.id)")
                #expect(image.height >= 16, "\(testCase.name) \(row.id)")
            }
        }
    }

    @MainActor
    @Test func everyFixtureCaseRenders() throws {
        for testCase in try cases() {
            let view = AIEChatView(data: testCase.data).frame(width: 360, height: 640)
            #expect(ImageRenderer(content: view).cgImage != nil, "\(testCase.name)")
        }
    }
}
