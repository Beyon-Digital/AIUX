import SwiftUI

// MARK: - Presentation

/// The suggestions to draw, and the event a press emits.
public struct AIESuggestionPresentation: Equatable, Sendable {
    public var suggestions: [AIESuggestionItemData]

    public init(data: AIESuggestionData) {
        suggestions = data.suggestions
    }

    /// Pressing a suggestion sends its prompt, or its label when it has no prompt.
    public static func event(for item: AIESuggestionItemData) -> AIEEvent {
        AIEEvent("aiux.suggestion.select", [
            "suggestionId": .string(item.id),
            "prompt": .string(item.prompt ?? item.label),
        ])
    }
}

// MARK: - Data view

/// A horizontal row of outline suggestion buttons. Renders nothing when empty.
///
///     AIESuggestionView(data: data) { event in send(event) }
public struct AIESuggestionView: View {
    private let data: AIESuggestionData
    private let onEvent: AIEEventHandler

    @Environment(\.aieComposerStyle) private var composerStyle
    @Environment(\.aieComposerInChat) private var inChat

    public init(data: AIESuggestionData, onEvent: @escaping AIEEventHandler = { _ in }) {
        self.data = data
        self.onEvent = onEvent
    }

    public var body: some View {
        let presentation = AIESuggestionPresentation(data: data)
        if !presentation.suggestions.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: AIESpace.s2) {
                    ForEach(presentation.suggestions) { item in
                        Button {
                            onEvent(AIESuggestionPresentation.event(for: item))
                        } label: {
                            Text(item.label)
                        }
                        .buttonStyle(.aie(.outline, size: .sm))
                        // Keeps each button at its width, so the row scrolls instead of squeezing.
                        .fixedSize()
                    }
                }
                .padding(.vertical, AIESpace.s1) // room for the focus ring
            }
            // Above a glass composer the conversation passes behind these buttons.
            .environment(\.aieFloatsOverContent, composerStyle.usesGlass(inChat: inChat))
            .aieScrollFade(.horizontal)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Suggestions")
        }
    }
}
