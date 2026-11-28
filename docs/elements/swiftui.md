# SwiftUI elements

Source: [`renderers/swiftui/Sources/AIUXElements`](../../renderers/swiftui/Sources/AIUXElements).
The `AIUXElements` target has no dependency on the Rust core or on `AIUXSwiftUI`.
Minimum platforms are iOS 18 and macOS 15 ([`Package.swift`](../../renderers/swiftui/Package.swift)).

```swift
import AIUXElements
```

Each element has a data model (`AIE<Name>Data`, `Codable`, `Hashable`), composable
slot views, and a data view `AIE<Name>View(data:onEvent:)`. Data models decode the
JSON from [`adapters/shared/src/elements.ts`](../../adapters/shared/src/elements.ts).
Unknown fields are ignored and unknown enum values fall back to the first documented case.

## Data views

Every element has a data view. Initialisers are shown exactly as declared.

| Element | View | Initialiser |
| --- | --- | --- |
| chat | `AIEChatView` | `init(data: AIEChatData, onEvent: AIEEventHandler = { _ in }, onAttach: (() -> Void)? = nil)` |
| message | `AIEMessageView` | `init(data: AIEMessageData, sources: [AIESourceData] = [], onEvent: AIEEventHandler = { _ in })` |
| prompt-input | `AIEPromptInputView` | `init(data: AIEPromptInputData, onEvent: AIEEventHandler = { _ in }, onAttach: (() -> Void)? = nil)` |
| suggestion | `AIESuggestionView` | `init(data: AIESuggestionData, onEvent: AIEEventHandler = { _ in })` |
| reasoning | `AIEReasoningView` | `init(data: AIEReasoningData, onEvent: AIEEventHandler = { _ in })` |
| chain-of-thought | `AIEChainOfThoughtView` | `init(data: AIEChainOfThoughtData)` |
| plan | `AIEPlanView` | `init(data: AIEPlanData, onEvent: AIEEventHandler = { _ in })` |
| task | `AIETaskView` | `init(data: AIETaskData, onEvent: AIEEventHandler = { _ in })` |
| queue | `AIEQueueView` | `init(data: AIEQueueData, onEvent: AIEEventHandler = { _ in })` |
| subagent | `AIESubagentView` | `init(data: AIESubagentData, onEvent: AIEEventHandler = { _ in })` |
| tool | `AIEToolView` | `init(data: AIEToolData, onEvent: AIEEventHandler = { _ in })` |
| terminal | `AIETerminalView` | `init(data: AIETerminalData, onEvent: AIEEventHandler = { _ in })` |
| test-results | `AIETestResultsView` | `init(data: AIETestResultsData, onEvent: AIEEventHandler = { _ in })` |
| stack-trace | `AIEStackTraceView` | `init(data: AIEStackTraceData, onEvent: AIEEventHandler = { _ in })` |
| confirmation | `AIEConfirmationView` | `init(data: AIEConfirmationData, onEvent: AIEEventHandler = { _ in })` |
| checkpoint | `AIECheckpointView` | `init(data: AIECheckpointData, onEvent: AIEEventHandler = { _ in })` |
| context | `AIEContextView` | `init(data: AIEContextData)` |
| inline-citation | `AIEInlineCitationView` | `init(data: AIEInlineCitationData, onEvent: AIEEventHandler = { _ in })` |
| sources | `AIESourcesView` | `init(data: AIESourcesData, onEvent: AIEEventHandler = { _ in })` |
| file-tree | `AIEFileTreeView` | `init(data: AIEFileTreeData, onEvent: AIEEventHandler = { _ in })` |
| model-selector | `AIEModelSelectorView` | `init(data: AIEModelSelectorData, onEvent: AIEEventHandler = { _ in })` |

`AIEEventHandler` is `(AIEEvent) -> Void`. `AIEEvent` has `action: String` and
`payload: [String: AIEJSONValue]`. Read payload values through the enum:

```swift
if case .string(let approvalID)? = event.payload["approvalId"] { ... }
```

## Conversation

`AIEChatView` lays out the whole conversation with the composer pinned below.
Decode the protocol JSON into `AIEChatData` with `JSONDecoder`, then pass it in.

```swift
import SwiftUI
import AIUXElements

struct ConversationScreen: View {
    let chat: AIEChatData
    let send: (String) -> Void

    var body: some View {
        AIEChatView(
            data: chat,
            onEvent: { event in
                switch event.action {
                case "aiux.composer.send":
                    if case .string(let text)? = event.payload["text"] { send(text) }
                case "aiux.composer.cancel":
                    cancelRun()
                default:
                    break
                }
            },
            onAttach: { presentFilePicker() }
        )
    }
}
```

`cancelRun()` and `presentFilePicker()` are the host's own functions. Use a new
`AIEChatView` per conversation (for example `.id(conversationID)`) so scroll
position and the draft do not carry over.

## Messages, tools and process

```swift
AIEMessageView(
    data: message,            // AIEMessageData from the protocol
    sources: sources,         // [AIESourceData] the host holds for "aiux-cite:<id>" links
    onEvent: { event in
        if event.action == "aiux.message.feedback" { saveFeedback(event) }
    }
)

AIEToolView(data: tool) { event in
    // "aiux.approval.resolve" with approvalId and decision ("approved" or "rejected")
    if event.action == "aiux.approval.resolve" { resolveApproval(event) }
}

AIEReasoningView(data: AIEReasoningData(text: "Comparing the two schemas.", streaming: true))
```

`AIEToolView` emits `aiux.approval.resolve` once per approval. The enum
`AIEToolDecision` has the raw values `approved` and `rejected`.

## Context and sources

```swift
AIEContextView(data: AIEContextData(usedTokens: 12_300, maxTokens: 200_000))

AIEInlineCitationView(data: citation) { event in   // AIEInlineCitationData from the protocol
    if event.action == "aiux.citation.open" { openSource(event) }
}
```

`aiux.citation.open` carries `sourceId` and `url`. The host opens the link.

## Composable parts

Composable pieces are public for custom layouts. The ones most hosts use:

- `AIEChat` (a generic container: `init(conversation:footer:)`), `AIEChatThinking`,
  `AIEChatEmpty`, `AIEChatMessage`, `AIEChatPart`
- `AIEMessageScroller` (generic over items and rows)
- `AIEPromptInput`, `AIEPromptInputAttachments`, `AIEPromptInputSubmitButton`
- `AIEPlan`, `AIEPlanStep`, `AIETask`, `AIETaskItem`, `AIEQueue`,
  `AIEQueueSection`, `AIEQueueItem`, `AIESubagent`, `AIESubagentCall`
- `AIETool`, `AIEToolInput`, `AIEToolOutput`, `AIEToolApproval`
- Primitives: `AIETrace`, `AIETraceLine`, `AIETraceCollapsible`, `AIEBubble`,
  `AIEBadge`, `AIEButtonStyle`, `AIEAttachment`, `AIEAttachmentGroup`,
  `AIEItem`, `AIEMarker`, `AIEProgress`, `AIEInputGroup`, `AIEMenu`,
  `AIEPopover`, `AIESpinner`, `AIEIcon`, `AIEMarkdown`

The `AIEChatView` path is the simplest; the composable path is for hosts that
need their own layout around a row or a composer.

## Theme

The palette is `AIEPalette`, with 17 colour roles. `AIEPalette.light` and
`AIEPalette.dark` come from [`AIETokens.swift`](../../renderers/swiftui/Sources/AIUXElements/Generated/AIETokens.swift),
which is generated from `design/tokens/aiux.tokens.json`.

```swift
ContentView()
    .aieTheme(AIEThemeValues(light: .light, dark: .dark))
```

`AIEThemeValues(light:dark:)` takes one palette per appearance. Build a custom
`AIEPalette` with the same 17 roles to re-theme. Views read the palette for the
current `ColorScheme`.

## Events

Each view emits `AIEEvent(action, payload)`. The actions are the same as on the
other platforms; see the [table in the overview](README.md#events).

## Gallery

Open `examples/ios-native/Gallery/AIUXGallery.xcodeproj` in Xcode and run the
`AIUXGallery` target on an iOS 18 or later simulator. The gallery is the quickest way
to check each element with sample data.
