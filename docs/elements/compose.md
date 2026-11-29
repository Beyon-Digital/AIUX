# Compose elements

Source: [`renderers/compose-elements`](../../renderers/compose-elements). Packages are
under `aiux.elements`: composables in `aiux.elements.elements`, data models in
`aiux.elements.model`, the theme in `aiux.elements.theme`, and the event type in
`aiux.elements.foundation`. The module has no dependency on the Rust core.

Each element has a data model (`AIE<Name>Data`, `@Serializable`), composable slot
functions, and a data view `AIE<Name>View(data, onEvent, modifier)`. Decode the
protocol JSON with kotlinx serialization; unknown keys are ignored when you set
`ignoreUnknownKeys = true`.

```kotlin
import aiux.elements.elements.AIEChatView
import aiux.elements.model.AIEChatData
import kotlinx.serialization.json.Json
```

## Data views

| Element | View | Signature |
| --- | --- | --- |
| chat | `AIEChatView` | `(data: AIEChatData, onEvent: AIEEventHandler = {}, modifier: Modifier = Modifier)` |
| message | `AIEMessageView` | `(data: AIEMessageData, onEvent, modifier, sources: List<AIESourceData> = emptyList(), avatar: (@Composable () -> Unit)? = null)` |
| prompt-input | `AIEPromptInputView` | `(data: AIEPromptInputData, onEvent, modifier)` |
| suggestion | `AIESuggestionView` | `(data: AIESuggestionData, onEvent, modifier)` |
| reasoning | `AIEReasoningView` | `(data: AIEReasoningData, onEvent, modifier)` |
| chain-of-thought | `AIEChainOfThoughtView` | `(data: AIEChainOfThoughtData, modifier)` |
| plan | `AIEPlanView` | `(data: AIEPlanData, onEvent, modifier)` |
| task | `AIETaskView` | `(data: AIETaskData, onEvent, modifier)` |
| queue | `AIEQueueView` | `(data: AIEQueueData, onEvent, modifier)` |
| subagent | `AIESubagentView` | `(data: AIESubagentData, onEvent, modifier)` |
| tool | `AIEToolView` | `(data: AIEToolData, onEvent, modifier)` |
| terminal | `AIETerminalView` | `(data: AIETerminalData, onEvent, modifier)` |
| test-results | `AIETestResultsView` | `(data: AIETestResultsData, onEvent, modifier)` |
| stack-trace | `AIEStackTraceView` | `(data: AIEStackTraceData, onEvent, modifier)` |
| confirmation | `AIEConfirmationView` | `(data: AIEConfirmationData, onEvent, modifier)` |
| checkpoint | `AIECheckpointView` | `(data: AIECheckpointData, onEvent, modifier)` |
| context | `AIEContextView` | `(data: AIEContextData, onEvent, modifier)` |
| inline-citation | `AIEInlineCitationView` | `(data: AIEInlineCitationData, onEvent, modifier)` |
| sources | `AIESourcesView` | `(data: AIESourcesData, onEvent, modifier)` |
| file-tree | `AIEFileTreeView` | `(data: AIEFileTreeData, onEvent, modifier)` |
| model-selector | `AIEModelSelectorView` | `(data: AIEModelSelectorData, onEvent, modifier)` |

`AIEEventHandler` is `(AIEEvent) -> Unit`. `AIEEvent` has `action: String` and
`payload: JsonObject`. Build events for tests with `AIEEvent.of(action, "key" to value)`.

## Conversation

`AIEChatView` lays out the conversation, suggestions and composer. Give it a
bounded height or put it in a `Modifier.weight(1f)` column, because the
conversation scrolls inside it.

```kotlin
@Composable
fun ConversationScreen(json: String, send: (String) -> Unit, cancel: () -> Unit) {
    val chat = remember(json) {
        Json { ignoreUnknownKeys = true }.decodeFromString<AIEChatData>(json)
    }
    AIEChatView(
        data = chat,
        onEvent = { event ->
            when (event.action) {
                "aiux.composer.send" -> event.payload["text"]?.jsonPrimitive?.content?.let(send)
                "aiux.composer.cancel" -> cancel()
            }
        },
        modifier = Modifier.fillMaxSize(),
    )
}
```

`jsonPrimitive` comes from `kotlinx.serialization.json`. Create a new chat state
per conversation so scroll position and the draft do not carry over.

For a composer without a transcript, use the stateful composable:

```kotlin
var draft by remember { mutableStateOf(TextFieldValue("")) }

AIEPromptInput(
    value = draft,
    onValueChange = { draft = it },
    onSend = {
        send(draft.text)
        draft = TextFieldValue("")
    },
    placeholder = "Ask a question",
)
```

## Reasoning and tools

```kotlin
AIEReasoningView(data = AIEReasoningData(text = "Comparing the two schemas.", streaming = true))

AIEToolView(
    data = tool,
    onEvent = { event ->
        // "aiux.approval.resolve" with approvalId and decision ("approved" or "rejected")
        if (event.action == "aiux.approval.resolve") resolveApproval(event)
    },
)
```

Composable forms of the process and result elements take a title and a content
lambda. For example:

```kotlin
AIEReasoning(title = "Thinking", streaming = true) {
    Text("Comparing the two schemas.")
}
```

`AIEReasoning(title, streaming, modifier, autoOpen, content)` opens while
streaming and closes afterwards. The reader's toggle wins.

## Context and sources

```kotlin
AIEContextView(data = AIEContextData(usedTokens = 12_300, maxTokens = 200_000))

AIEInlineCitationView(
    data = citation,          // AIEInlineCitationData from the protocol
    onEvent = { event ->
        if (event.action == "aiux.citation.open") openSource(event)
    },
)
```

`aiux.citation.open` carries `sourceId` and `url`. The host opens the link.

## Composable parts

Each element also has composable slot functions. These are the signatures most
hosts use:

- `AIEChatThinking(modifier)`, `AIEChatEmpty(title, description, modifier)`,
  `AIEChatMessage(message, modifier, thinking, onEvent)`
- `AIEPromptInput(value, onValueChange, onSend, modifier, status, placeholder, enabled, canSend, onStop, attachments, ...)`,
  `AIEPromptInputAttachment`, `AIEPromptInputAttachButton`, `AIEPromptInputSubmit`
- `AIEMessage(role, modifier, avatar, header, menu, feedback, onAction, footer, content)`,
  `AIEMessageAvatar`, `AIEMessageContent`, `AIEMessageError`, `AIEMessageActions`
- `AIEReasoning(title, streaming, modifier, autoOpen, content)`
- `AIETool(title, modifier, status, collapsible, autoOpen, content)`,
  `AIEToolInput(input, modifier)`, `AIEToolOutput(output, errorText, modifier)`
- `AIEPlan(title, modifier, status, description, automaticOpen, content)`
- `AIETerminal(title, modifier, status, automaticOpen, defaultOpen, copyText, onClear, content)`
- `AIETestResults(title, status, modifier, durationMs, defaultOpen, content)`
- `AIEStackTrace(title, copyText, modifier, defaultOpen, content)`
- `AIESources(title, modifier, defaultOpen, content)`
- `AIESubagent(title, modifier, status, description, model, automaticOpen, content)`
- `AIETask(title, modifier, status, automaticOpen, content)`
- `AIEQueue(modifier, content)`, `AIEQueueSection`, `AIEQueueItem`
- `AIEContext(title, modifier, content)`
- `AIEInlineCitation(sources, modifier, onOpen)`
- `AIECheckpoint(label, modifier, onRestore)`
- `AIEModelSelector(title, groups, onSelect, modifier, enabled, accessibilityLabel)`
- `AIEMessageScroller(items, key, modifier, autoScroll, defaultPosition, previousItemPeek, isAnchor, state, row)`
- Primitives: `AIETrace`, `AIETraceLine`, `AIETraceCollapsible`, `AIEButton`,
  `AIEBadge`, `AIEProgress`, `AIEItem`, `AIEMarker`, `AIEBubble`,
  `AIEAttachment`, `AIEAttachmentGroup`, `AIEInputGroup`, `AIEMenu`,
  `AIEPopover`, `AIETooltip`, `AIESpinner`, `AIEIcon`, `AIEMarkdown`,
  `Modifier.aieShimmer(active)`

Parameter lists for the less common slots are in their source files under
`renderers/compose-elements/src/main/kotlin/aiux/elements/`.

## Theme

`AIETheme` maps the 17 colour roles of `AIEPalette` onto Material and the element
styles. Its signature is:

```kotlin
fun AIETheme(
    darkTheme: Boolean = isSystemInDarkTheme(),
    light: AIEPalette = AIEPalette.Light,
    dark: AIEPalette = AIEPalette.Dark,
    content: @Composable () -> Unit,
)
```

To change the accent, copy one palette and wrap your content:

```kotlin
AIETheme(
    light = AIEPalette.Light.copy(primary = Color(0xFF7C3AED)),
    dark = AIEPalette.Dark.copy(primary = Color(0xFFA78BFA)),
) {
    AIEChatView(data = chat)
}
```

The default palettes are generated into
[`AIETokens.kt`](../../renderers/compose-elements/src/main/kotlin/aiux/elements/theme/AIETokens.kt)
from `design/tokens/aiux.tokens.json`. Do not edit that file.

## Events

Every view emits `AIEEvent(action, payload)`. See the [table in the overview](README.md#events)
for the actions and their payloads.

## Gallery

From the repository root, install the Android gallery on an emulator or device:

```sh
./gradlew :examples:android-gallery:installDebug
```

The gallery app id is `aiux.gallery`.
