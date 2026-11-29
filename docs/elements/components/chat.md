# Chat

A full conversation: messages, suggestions and the composer, drawn from one `ChatData` value.

[Data and API reference](../reference/chat.md) · [All elements](../README.md)

## When to use

Use `chat` for a whole conversation with a transcript and a composer. Use [`message`](message.md) to draw one message in your own layout, [`prompt-input`](prompt-input.md) for a composer with no transcript, and [`suggestion`](suggestion.md) for follow-up prompts outside a chat.

Give the chat a bounded height. The conversation scrolls inside it, and the composer stays pinned below.

## Quick start

### Web

The stylesheet is loaded once with `import "@beyond-digital/aiux-web/styles.css";` in the app entry. `ChatView` takes the data and an `onEvent` handler. It emits `aiux.composer.send` with the draft text, and `aiux.composer.cancel` when the reader presses Stop.

```tsx check
import type { ChatData, ElementEvent } from "@beyond-digital/aiux-protocol-types/elements";
import { ChatView } from "@beyond-digital/aiux-web/elements";

declare function sendToBackend(text: string): void;
declare function cancelRun(): void;
declare function attachFiles(files: File[]): void;

const chat: ChatData = {
  status: "ready",
  messages: [
    { id: "m1", role: "user", text: "Why does the nightly export skip rows with a null `customer_id`?" },
    {
      id: "m2",
      role: "assistant",
      text: "The export uses an **inner join**, so rows without a customer never reach the output.",
      actions: ["copy", "good", "bad"],
    },
  ],
  input: { placeholder: "Send a message", status: "ready", canAttach: true },
};

export function Conversation() {
  function onEvent(event: ElementEvent) {
    switch (event.action) {
      case "aiux.composer.send":
        sendToBackend(String(event.payload.text ?? ""));
        break;
      case "aiux.composer.cancel":
        cancelRun();
        break;
    }
  }

  return (
    <div style={{ height: "100dvh" }}>
      <ChatView data={chat} onEvent={onEvent} onFiles={attachFiles} />
    </div>
  );
}
```

### SwiftUI

`AIEChatView` lays out the conversation with the composer pinned below. Decode the protocol JSON into `AIEChatData` and pass it in. Give the view a new `.id(_:)` for each conversation so the scroll position and the draft do not carry over.

```swift check
import SwiftUI
import AIUXElements

struct ConversationScreen: View {
    static let sample = AIEChatData(
        messages: [
            AIEChatMessageData(
                id: "m1",
                role: .user,
                text: "Why does the nightly export skip rows with a null `customer_id`?"
            ),
            AIEChatMessageData(
                id: "m2",
                role: .assistant,
                text: "The export uses an **inner join**, so rows without a customer never reach the output.",
                actions: [AIEMessageAction.copy, .good, .bad]
            ),
        ],
        input: AIEPromptInputData(placeholder: "Send a message", status: .ready, canAttach: true)
    )

    let chat: AIEChatData = ConversationScreen.sample
    let send: (String) -> Void
    let cancel: () -> Void

    var body: some View {
        AIEChatView(
            data: chat,
            onEvent: { event in
                switch event.action {
                case "aiux.composer.send":
                    if case .string(let text)? = event.payload["text"] { send(text) }
                case "aiux.composer.cancel":
                    cancel()
                default:
                    break
                }
            },
            onAttach: { presentFilePicker() }
        )
    }

    private func presentFilePicker() {}
}
```

### Compose

`AIEChatView` takes the data and an `onEvent` handler. Give it a bounded height, or place it in a column with `Modifier.weight(1f)`. It applies the keyboard inset itself.

```kotlin check
import aiux.elements.elements.AIEChatView
import aiux.elements.model.AIEChatData
import aiux.elements.model.AIEChatMessageData
import aiux.elements.model.AIEChatStatus
import aiux.elements.model.AIEMessageAction
import aiux.elements.model.AIEMessageRole
import aiux.elements.model.AIEPromptInputData
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import kotlinx.serialization.json.jsonPrimitive

val sampleChat = AIEChatData(
    messages = listOf(
        AIEChatMessageData(
            id = "m1",
            role = AIEMessageRole.USER,
            text = "Why does the nightly export skip rows with a null `customer_id`?",
        ),
        AIEChatMessageData(
            id = "m2",
            role = AIEMessageRole.ASSISTANT,
            text = "The export uses an **inner join**, so rows without a customer never reach the output.",
            actions = listOf(AIEMessageAction.COPY, AIEMessageAction.GOOD, AIEMessageAction.BAD),
        ),
    ),
    input = AIEPromptInputData(placeholder = "Send a message", status = AIEChatStatus.READY, canAttach = true),
)

@Composable
fun ConversationScreen(send: (String) -> Unit, cancel: () -> Unit) {
    AIEChatView(
        data = sampleChat,
        onEvent = { event ->
            if (event.action == "aiux.composer.send") event.payload["text"]?.jsonPrimitive?.content?.let(send)
            if (event.action == "aiux.composer.cancel") cancel()
        },
        modifier = Modifier.fillMaxSize(),
    )
}
```

### Expo

`AIChat` fills its parent by default and scrolls its own content. Give it a `key` per conversation.

```tsx check
import { View } from "react-native";
import { AIChat } from "@beyond-digital/aiux-expo/elements";
import type { ChatData, ElementEvent } from "@beyond-digital/aiux-expo/elements";

declare function sendToBackend(text: string): void;

const chat: ChatData = {
  status: "ready",
  messages: [{ id: "m1", role: "user", text: "Summarise the open pull requests." }],
  input: { placeholder: "Send a message", status: "ready" },
};

export function Thread({ conversationId }: { conversationId: string }) {
  return (
    <View style={{ flex: 1 }}>
      <AIChat
        key={conversationId}
        data={chat}
        theme={{ colorScheme: "system" }}
        onEvent={(event: ElementEvent) => {
          if (event.action === "aiux.composer.send") sendToBackend(String(event.payload.text ?? ""));
        }}
      />
    </View>
  );
}
```

## Composing with slot components

Use the slot components when the transcript needs its own layout, for example a custom row or a composer in a different place. The data view is the simplest path; slots are for hosts that need control.

### SwiftUI

`AIEChat` takes a conversation and a footer. `AIEMessageScroller` lays out the rows, and `AIEChatMessage` draws each one.

```swift check
import SwiftUI
import AIUXElements

struct SlotConversation: View {
    let chat: AIEChatData
    let onEvent: AIEEventHandler

    var body: some View {
        let presentation = AIEChatPresentation(data: chat)
        AIEChat {
            AIEMessageScroller(items: presentation.rows, isAnchor: \.isAnchor) { row in
                if let message = row.message {
                    AIEChatMessage(message: message, thinking: row.showsThinking, onEvent: onEvent)
                } else {
                    AIEChatThinking()
                }
            }
        } footer: {
            AIEPromptInputView(data: presentation.input, onEvent: onEvent)
        }
    }
}
```

### Compose

`AIEMessageScroller` scrolls the messages, and `AIEChatMessage` draws each one. `AIEPromptInput` takes the draft as state owned by the host.

```kotlin check
import aiux.elements.elements.AIEChatMessage
import aiux.elements.elements.AIEPromptInput
import aiux.elements.foundation.AIEEvent
import aiux.elements.model.AIEChatData
import aiux.elements.model.AIEMessageRole
import aiux.elements.scroller.AIEMessageScroller
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.input.TextFieldValue

@Composable
fun SlotConversation(chat: AIEChatData, onEvent: (AIEEvent) -> Unit, send: (String) -> Unit) {
    var draft by remember { mutableStateOf(TextFieldValue("")) }

    Column(Modifier.fillMaxSize()) {
        AIEMessageScroller(
            items = chat.messages,
            key = { it.id },
            modifier = Modifier.weight(1f),
            autoScroll = true,
            isAnchor = { it.role == AIEMessageRole.USER },
        ) { message ->
            AIEChatMessage(message = message, onEvent = onEvent)
        }
        AIEPromptInput(
            value = draft,
            onValueChange = { draft = it },
            onSend = {
                send(draft.text)
                draft = TextFieldValue("")
            },
            placeholder = "Send a message",
        )
    }
}
```

## States

| State | What the reader sees |
| --- | --- |
| `ready`, no messages | The empty title and description, one line each, centred. The composer is below. |
| `ready`, with messages | The transcript. The reader's latest message settles near the top. |
| `submitted` | The composer's send button shows a spinner. |
| `streaming` | The reply grows with a caret. A shimmering "Thinking" line shows while the reply has no text yet. The composer shows Stop. |
| Reader scrolled away from the end | A round "Scroll to end" button appears at the bottom centre. |
| `error` | The message's `errorText` shows as a destructive line with Retry. The composer can send again. |

## Events

Events from a message part also carry `messageId` and `partId`, so the host can find the target.

| Action | Payload | What the host should do |
| --- | --- | --- |
| `aiux.composer.send` | `text`, `attachmentIds`, `modelId?`, `effortId?` | Send the message. The element clears the draft. |
| `aiux.composer.cancel` | none | Stop the running reply. |
| `aiux.composer.change` | `text` | Keep the draft only if the host needs it. |
| `aiux.composer.attach` | none | Open the file picker. Files then arrive through `onFiles` or the platform picker. |
| `aiux.composer.attachment.remove` | `attachmentId` | Remove the file from the host's list. |
| `aiux.model.select` | `modelId` | Store the chosen model for the next send. |
| `aiux.effort.select` | `effortId` | Store the chosen effort for the next send. |
| `aiux.approval.resolve` | `approvalId`, `decision` | Resolve the tool approval with `approved` or `rejected`. |
| `aiux.checkpoint.restore` | `checkpointId` | Restore the conversation to that checkpoint. |
| `aiux.suggestion.select` | `suggestionId`, `prompt` | Send `prompt` as the next message. |
| `aiux.file.select` | `path` | Open the file in the host. |
| `aiux.citation.open` | `sourceId`, `url` | Open `url`. The element does not open it. |
| `aiux.link.open` | `url` | Open the link in the host. |
| `aiux.attachment.open` | `attachmentId` | Open the attachment. |
| `aiux.message.copy` | `messageId` | Optional: record the copy. The element copies the text. |
| `aiux.message.retry` | `messageId` | Regenerate the reply. |
| `aiux.message.edit` | `messageId` | Open the message for editing. |
| `aiux.message.feedback` | `messageId`, `value` | Store `good` or `bad`. |
| `aiux.stacktrace.openFrame` | `file`, `line?`, `column?` | Open the source location. |
| `aiux.terminal.clear` | none | Clear the terminal output held by the host. |
| `aiux.error.retry` | `messageId`, `code?` | Retry the failed request. |

## Behaviour and accessibility

- The conversation follows new content only while the reader is at the end. Scrolling away releases it; returning to the end or pressing "Scroll to end" resumes it.
- Enter sends and Shift+Enter adds a line. Enter does not send while an input method is composing text. On the software keyboard, return adds a line.
- The column is at most 720 wide.
- Text from user, system and tool messages is shown as written, not as markdown. Remote images in markdown are never loaded automatically; the alt text shows as a link.
- Icon-only buttons have accessible labels. Decorative icons are hidden from assistive technology.
- Touch targets are at least 44 pt on Apple platforms and 48 dp on Android.
- Animation follows the reader's reduced-motion setting and any app motion setting.
- Colour is never the only signal of state. Errors also show text.

### Composer glass on iOS 26 and later

On iOS 26 and later, the SwiftUI chat composer uses Liquid Glass automatically. It floats above the bottom safe area and the keyboard, and the transcript scrolls underneath it. Controls inside stay plain, and the send button stays solid. On iOS 18 to 25, and in builds made with an older Xcode, the composer is the solid bordered style.

To turn glass off, apply the style to the view that contains the chat:

```swift
AIEChatView(data: chat).aieComposerStyle(.solid)
```

Android and web are unchanged.
