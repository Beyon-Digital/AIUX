import SwiftUI
import XCTest
import AIUXElements
@testable import AIUXSwiftUI

/// Which footer actions a host's offer puts under which messages.
final class AIUXMessageActionsTests: XCTestCase {

    private func model(_ messages: String) throws -> AIUXChatModel {
        let json = #"{"messages":[\#(messages)]}"#
        return AIUXChatMapping.chatModel(from: try JSONDecoder().decode(AIUXSnapshot.self, from: Data(json.utf8)))
    }

    private func message(_ id: String, _ role: String, _ text: String? = "Words", status: String = "complete") -> String {
        let parts = text.map { #"{"id":"\#(id)-p","type":"text","text":"\#($0)"}"# } ?? ""
        return #"{"id":"\#(id)","role":"\#(role)","status":"\#(status)","parts":[\#(parts)]}"#
    }

    private let offer = AIUXMessageActions(json: #"""
        {"assistant":["copy","good","bad"],"latestAssistant":["copy","retry","good","bad"],
         "latestUser":["edit"],"feedback":{"a1":"good"}}
        """#)

    private func offered(_ messages: [String]) throws -> [String: [AIEMessageAction]] {
        var mapped = try model(messages.joined(separator: ","))
        try XCTUnwrap(offer).apply(to: &mapped)
        return Dictionary(uniqueKeysWithValues: mapped.chat.messages.map { ($0.id, $0.actions ?? []) })
    }

    func testLatestMessagesGetTheirOwnActions() throws {
        let actions = try offered([
            message("u1", "user"), message("a1", "assistant"),
            message("u2", "user"), message("a2", "assistant"),
        ])
        XCTAssertEqual(actions["u1"], [])
        XCTAssertEqual(actions["a1"], [.copy, .good, .bad])
        XCTAssertEqual(actions["u2"], [.edit])
        XCTAssertEqual(actions["a2"], [.copy, .retry, .good, .bad])
    }

    func testNothingIsOfferedUnderAReplyStillArrivingOrWithoutWords() throws {
        let actions = try offered([
            message("a1", "assistant"), message("a2", "assistant", nil),
            message("a3", "assistant", "Half", status: "streaming"),
        ])
        // An earlier reply never becomes "latest" because a later one cannot be acted on.
        XCTAssertEqual(actions["a1"], [.copy, .good, .bad])
        XCTAssertEqual(actions["a2"], [])
        XCTAssertEqual(actions["a3"], [])
    }

    func testFeedbackMarksItsMessage() throws {
        var mapped = try model([message("a1", "assistant"), message("a2", "assistant")].joined(separator: ","))
        try XCTUnwrap(offer).apply(to: &mapped)
        XCTAssertEqual(mapped.chat.messages.map(\.feedback), [.good, nil])
    }

    func testUnknownWordsAreDroppedRatherThanReadAsAnotherAction() throws {
        let strange = try XCTUnwrap(AIUXMessageActions(json: #"{"assistant":["share","retry"],"feedback":{"a1":"meh"}}"#))
        XCTAssertEqual(strange.assistant, [.retry])
        XCTAssertTrue(strange.feedback.isEmpty)
        XCTAssertNil(AIUXMessageActions(json: "not json"))
    }
}
