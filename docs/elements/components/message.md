# Message

One chat message: its bubble, markdown text, attachments, footer actions and error line.

[Data and API reference](../reference/message.md) · [All elements](../README.md)

## When to use

Use `message` to draw a single message, for example in a custom transcript or a detail view. Use [`chat`](chat.md) for a whole conversation, which already lays out messages, suggestions and the composer. Use [`inline-citation`](inline-citation.md) for one cited sentence that is not a whole message.

The reader's messages are muted bubbles aligned to the end. Assistant messages are plain text aligned to the start.

## Quick start

### Web

`MessageView` takes the data, the sources for `aiux-cite:` links in the text, and an `onEvent` handler. Footer actions are part of the data: list them in `actions` and set `feedback` to show the chosen state.

```tsx check
import type { ElementEvent, MessageData } from "@beyond-digital/aiux-protocol-types/elements";
import { MessageView } from "@beyond-digital/aiux-web/elements";

declare function saveFeedback(messageId: string, value: string): void;
declare function retryReply(messageId: string): void;

const answer: MessageData = {
  id: "m2",
  role: "assistant",
  text: "Request bodies over 1 MB are rejected ([function limits](aiux-cite:s1)).",
  actions: ["copy", "retry", "good", "bad"],
  feedback: "good",
};

const sources = [
  {
    id: "s1",
    url: "https://docs.example-runtime.dev/functions/limits",
    title: "Function limits",
  },
];

export function Answer() {
  function onEvent(event: ElementEvent) {
    switch (event.action) {
      case "aiux.message.feedback":
        saveFeedback(String(event.payload.messageId ?? ""), String(event.payload.value ?? ""));
        break;
      case "aiux.message.retry":
      case "aiux.error.retry":
        retryReply(String(event.payload.messageId ?? ""));
        break;
    }
  }

  return <MessageView data={answer} sources={sources} onEvent={onEvent} />;
}
```

### SwiftUI

`AIEMessageView` draws the data. Its `sources` array resolves `aiux-cite:<id>` links. A long press on the text opens the footer actions.

```swift check
import SwiftUI
import AIUXElements

struct AnswerView: View {
    static let answer = AIEMessageData(
        id: "m2",
        role: .assistant,
        text: "Request bodies over 1 MB are rejected ([function limits](aiux-cite:s1)).",
        actions: [.copy, .retry, .good, .bad],
        feedback: .good
    )

    static let sources = [
        AIESourceData(
            id: "s1",
            url: "https://docs.example-runtime.dev/functions/limits",
            title: "Function limits"
        ),
    ]

    let onEvent: AIEEventHandler

    var body: some View {
        AIEMessageView(data: AnswerView.answer, sources: AnswerView.sources, onEvent: onEvent)
    }
}
```

### Compose

`AIEMessageView` draws the data. Pass `sources` for the citations in the text.

```kotlin check
import aiux.elements.elements.AIEMessageView
import aiux.elements.foundation.AIEEvent
import aiux.elements.model.AIEFeedback
import aiux.elements.model.AIEMessageAction
import aiux.elements.model.AIEMessageData
import aiux.elements.model.AIEMessageRole
import aiux.elements.model.AIESourceData
import androidx.compose.runtime.Composable

val answer = AIEMessageData(
    id = "m2",
    role = AIEMessageRole.ASSISTANT,
    text = "Request bodies over 1 MB are rejected ([function limits](aiux-cite:s1)).",
    actions = listOf(AIEMessageAction.COPY, AIEMessageAction.RETRY, AIEMessageAction.GOOD, AIEMessageAction.BAD),
    feedback = AIEFeedback.GOOD,
)

val answerSources = listOf(
    AIESourceData(id = "s1", url = "https://docs.example-runtime.dev/functions/limits", title = "Function limits"),
)

@Composable
fun Answer(onEvent: (AIEEvent) -> Unit) {
    AIEMessageView(data = answer, sources = answerSources, onEvent = onEvent)
}
```

### Expo

`AIMessage` is the same element for React Native. It takes the same data and events.

```tsx check
import { View } from "react-native";
import { AIMessage } from "@beyond-digital/aiux-expo/elements";
import type { ElementEvent, MessageData } from "@beyond-digital/aiux-expo/elements";

declare function handleEvent(event: ElementEvent): void;

const answer: MessageData = {
  id: "m2",
  role: "assistant",
  text: "The export uses an **inner join**, so rows without a customer never reach the output.",
  actions: ["copy", "good", "bad"],
};

export function Answer() {
  return (
    <View>
      <AIMessage data={answer} onEvent={handleEvent} />
    </View>
  );
}
```

## Composing with slot components

Use the slots to build the message from parts: content, the footer actions and an error line, in your own order.

### SwiftUI

`AIEMessageResponse` draws markdown with the caret while streaming. `AIEMessageActions` draws the footer buttons.

```swift check
import SwiftUI
import AIUXElements

struct CustomAnswer: View {
    let onAction: (AIEMessageAction) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            AIEMessageResponse("Request bodies over 1 MB are rejected.")
            AIEMessageActions(actions: [.copy, .good, .bad], feedback: .good, onAction: onAction)
        }
    }
}
```

### Compose

`AIEMessage` draws the bubble and alignment for a role. Put `AIEMessageContent` in the body and `AIEMessageActions` in the footer.

```kotlin check
import aiux.elements.elements.AIEMessage
import aiux.elements.elements.AIEMessageActions
import aiux.elements.elements.AIEMessageContent
import aiux.elements.model.AIEFeedback
import aiux.elements.model.AIEMessageAction
import aiux.elements.model.AIEMessageRole
import androidx.compose.runtime.Composable

@Composable
fun CustomAnswer(onAction: (AIEMessageAction) -> Unit) {
    AIEMessage(
        role = AIEMessageRole.ASSISTANT,
        header = "Assistant",
        footer = {
            AIEMessageActions(
                actions = listOf(AIEMessageAction.COPY, AIEMessageAction.GOOD, AIEMessageAction.BAD),
                onAction = onAction,
                feedback = AIEFeedback.GOOD,
            )
        },
    ) {
        AIEMessageContent(text = "Request bodies over 1 MB are rejected.", role = AIEMessageRole.ASSISTANT)
    }
}
```

## States

| State | What the reader sees |
| --- | --- |
| Assistant, streaming | Markdown renders as it arrives, with a caret. Unfinished syntax does not show raw markers. |
| Reader's message | A muted bubble aligned to the end. Attachments sit above it. |
| Attachments only (no text) | The bubble is hidden. The attachments show alone. |
| `errorText` set | A destructive line with a Retry button under the text. |
| Feedback set to `good` or `bad` | The chosen button shows its selected state, and its icon fills. |
| Copy pressed | The copy icon becomes a check for 2 seconds. "Copied" is announced. |
| Attachment uploading or processing | The attachment title shimmers, with progress when known. |
| Attachment in error | The attachment shows its reason as destructive text. |
| Remote image in markdown | The alt text shows as a link. The image is not loaded. |

## Events

| Action | Payload | What the host should do |
| --- | --- | --- |
| `aiux.message.copy` | `messageId` | Optional: record the copy. The element copies the text. |
| `aiux.message.retry` | `messageId` | Regenerate the reply. |
| `aiux.message.edit` | `messageId` | Open the message for editing. |
| `aiux.message.feedback` | `messageId`, `value` | Store `good` or `bad`. Pressing the same value again clears it. |
| `aiux.error.retry` | `messageId`, `code?` | Retry the failed request. |
| `aiux.citation.open` | `sourceId`, `url`, `messageId?`, `partId?` | Open `url`. The element does not open it. |
| `aiux.link.open` | `url`, `messageId?`, `partId?` | Open the link in the host. |
| `aiux.attachment.open` | `attachmentId` | Open the attachment. |

## Behaviour and accessibility

- Footer actions are icon buttons with accessible labels. Feedback is shown by state as well as by colour.
- On SwiftUI and Compose, a long press on the message offers the same actions as a menu.
- Text from user and system messages is shown as written, not as markdown. Only assistant text is markdown.
- Markdown links are emitted as `aiux.link.open`. The host decides whether to open them.
- `aiux-cite:<id>` links become citation buttons only when a source with that `id` is passed. Unknown ids stay as plain text.
- Motion and touch targets follow the same rules as the rest of the elements: 44 pt or 48 dp targets, and reduced motion honoured.

[Full API reference](../reference/message.md)
