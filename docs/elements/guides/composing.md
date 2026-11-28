# Composing

Each element is built in three layers. Choose the layer that matches how much
of the screen you control.

| Layer | What it is | Use it when |
| --- | --- | --- |
| Data model | A serialisable value (`ChatData`, `ToolData`, ...) defined in [`elements.ts`](../../../adapters/shared/src/elements.ts) and mirrored on each platform | You hold the state and want the element to render it |
| Data view | One component that takes the whole model and an `onEvent` handler | Most screens. Start here |
| Composable parts | Slot components such as a trigger, a content area or a trace line | You need a different layout around one part of an element |

## Start with the data view

A data view renders a complete element from its data. The conversation view
(`chat`) is the largest one. It lays out messages, the parts inside each
message, suggestions above the composer, and the prompt input.

| Element | Web | SwiftUI | Compose | Expo |
| --- | --- | --- | --- | --- |
| Conversation | `ChatView` | `AIEChatView` | `AIEChatView` | `AIChat` |
| Composer | `PromptInputView` | `AIEPromptInputView` | `AIEPromptInputView` | `AIPromptInput` |
| Message | `MessageView` | `AIEMessageView` | `AIEMessageView` | `AIMessage` |
| Tool call | `ToolView` | `AIEToolView` | `AIEToolView` | `AITool` |

The complete list, with each element's signature and events, is in the
[generated reference](../reference/README.md). Each element also has a page in
[components](../README.md#components).

A conversation is data, and the views do not keep it. Keep the message list in
your own state, change it when the host knows something new, and pass it in
again. A view keeps only what is local to it: whether a row is open, a copied
flag, and the composer draft.

### Parts of a message

A message holds either `text` (markdown, or literal for user, system and tool
roles) or a list of `parts`. Parts are rendered in order, and each has its own
element.

```tsx check
import type { ChatData } from "@beyond-digital/aiux-protocol-types/elements";
import { ChatView } from "@beyond-digital/aiux-web/elements";

export const chat: ChatData = {
  status: "streaming",
  messages: [
    { id: "u1", role: "user", text: "Which files changed?" },
    {
      id: "a1",
      role: "assistant",
      streaming: true,
      parts: [
        { type: "reasoning", id: "r1", text: "Comparing the trees.", streaming: true },
        { type: "tool", id: "t1", name: "git-diff", state: "output-available", output: ["2 files"] },
        { type: "text", id: "x1", text: "Two files changed." },
      ],
    },
  ],
  input: { placeholder: "Ask a follow-up", status: "streaming" },
};

export function Thread() {
  return (
    <div style={{ height: "100dvh" }}>
      <ChatView data={chat} />
    </div>
  );
}
```

Each part has a `type` and an `id`. The `id` is what events carry back, so keep
it stable while the part streams.

## Composable parts

When a data view is too rigid, build the layout from parts. Each platform names
its parts differently, so read the page for the element you are composing. The
pattern is the same: a container, a trigger that opens it, and a content area.

| Platform | Example parts |
| --- | --- |
| Web | `Reasoning`, `ReasoningTrigger`, `ReasoningContent`, `Response` (markdown), `Tool`, `ToolHeader`, `ToolContent` |
| SwiftUI | `AIETrace`, `AIETraceLine`, `AIETraceCollapsible`, `AIEBubble`, `AIEMarkdown`, `AIEAttachment` |
| Compose | `AIEReasoning(title, streaming) { ... }`, `AIETool(...)`, `AIEMarkdown`, `AIETraceLine` |
| Expo | None. Expo exports only the element views, because each one is a native view. |

Web composes the reasoning element like this:

```tsx check
import { Reasoning, ReasoningContent, ReasoningTrigger, Response } from "@beyond-digital/aiux-web/elements";

export function Thinking({ text, streaming }: { text: string; streaming: boolean }) {
  return (
    <Reasoning streaming={streaming} durationMs={4200}>
      <ReasoningTrigger />
      <ReasoningContent>
        <Response>{text}</Response>
      </ReasoningContent>
    </Reasoning>
  );
}
```

Compose uses a titled container with a content lambda:

```kotlin check
import aiux.elements.elements.AIEReasoning
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable

@Composable
fun Thinking(text: String, streaming: Boolean) {
    AIEReasoning(title = "Thinking", streaming = streaming) {
        Text(text)
    }
}
```

SwiftUI exposes the trace primitives as public types, with initialisers that
are documented in the [SwiftUI platform page](../swiftui.md#composable-parts)
and the reference. Build a row with `AIETraceLine` inside `AIETraceCollapsible`
rather than copying the internals of a data view.

## Standalone composer

The prompt input works without a transcript. Pass it its own data, and handle
`aiux.composer.send` yourself.

```swift check
import SwiftUI
import AIUXElements

struct StandaloneComposer: View {
    var body: some View {
        AIEPromptInputView(data: Self.input, onEvent: { event in
            if event.action == "aiux.composer.send" {
                _ = event.payload["text"]
            }
        })
    }

    private static let input = AIEPromptInputData(placeholder: "Ask a question", status: .ready)
}
```

## Layout rules

- **Web.** `ChatView` scrolls inside its parent, so the parent needs a height
  (`100dvh`, or `flex: 1` in a sized column). Put the composer inside the same
  element; do not position it yourself.
- **SwiftUI.** `AIEChatView` pins the composer to the bottom of its space and
  respects the safe area and the keyboard. Use `.id(conversationID)` to reset the
  scroll position and the draft for a new conversation.
- **Compose.** Give `AIEChatView` a bounded size. It scrolls its own content.
- **Expo.** `AIChat` fills its parent by default (`sizing="fill"`). Give the
  parent a height and a `key` per conversation. Other element views size to their
  content (`sizing="intrinsic"`).

## Rules that hold on every platform

- Elements do not talk to a session or a network. They render the data they are given.
- Open and closed state follows the reader's last choice. The element opens when
  it streams, and the reader's toggle always wins. Do not try to control it with
  data alone after the reader has acted.
- Events from message parts carry `messageId` and `partId`, so the host can find
  the target. Use those ids, not the row index.
- Remote images in markdown are never loaded. See [security](security.md).
