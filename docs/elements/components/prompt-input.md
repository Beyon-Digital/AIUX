# Prompt input

The composer: a growing text area, attachments, a model selector and the send, spinner or stop button.

[Data and API reference](../reference/prompt-input.md) · [All elements](../README.md)

## When to use

Use `prompt-input` for a message composer, usually pinned under a transcript. Inside a [`chat`](chat.md), the composer is already included. Use [`model-selector`](model-selector.md) on its own for a model menu outside the composer. Use [`suggestion`](suggestion.md) for example prompts above the composer.

The composer owns the draft. The host sends the text and decides what happens next.

## Quick start

### Web

`PromptInputView` draws the data. Its `value` sets the starting text. A later change from the host replaces the draft. Pressing send emits `aiux.composer.send` with the text and the attachment ids, then clears the draft.

```tsx check
import type { ElementEvent, PromptInputData } from "@beyond-digital/aiux-protocol-types/elements";
import { PromptInputView } from "@beyond-digital/aiux-web/elements";

declare function sendToBackend(text: string, modelId?: string): void;
declare function cancelRun(): void;
declare function attachFiles(files: File[]): void;

const composer: PromptInputData = {
  value: "",
  placeholder: "Ask about this repository",
  status: "ready",
  canAttach: true,
  modelSelector: {
    models: [
      { id: "fast-1", name: "Fast", provider: "Acme AI" },
      { id: "deep-1", name: "Deep", provider: "Acme AI" },
    ],
    selectedModelId: "fast-1",
  },
};

export function Composer() {
  function onEvent(event: ElementEvent) {
    switch (event.action) {
      case "aiux.composer.send":
        sendToBackend(String(event.payload.text ?? ""), event.payload.modelId as string | undefined);
        break;
      case "aiux.composer.cancel":
        cancelRun();
        break;
    }
  }

  return <PromptInputView data={composer} onEvent={onEvent} onFiles={attachFiles} />;
}
```

### SwiftUI

`AIEPromptInput` is the composer with slots. The host owns the text, so it passes a `Binding`. It sends on the send button and on hardware Return, and it ignores both unless `canSend` is true.

```swift check
import SwiftUI
import AIUXElements

struct Composer: View {
    let onSend: (String) -> Void
    @State private var text = ""
    @State private var files: [AIEAttachmentData] = []

    var body: some View {
        AIEPromptInput(
            text: $text,
            placeholder: "Ask about this repository",
            canSend: !text.isEmpty || !files.isEmpty,
            onSend: {
                onSend(text)
                text = ""
            },
            attachments: {
                AIEPromptInputAttachments(attachments: files) { file in
                    files.removeAll { $0.id == file.id }
                }
            },
            actions: {
                AIEPromptInputAttachButton { pickFiles() }
            }
        )
    }

    private func pickFiles() {}
}
```

`AIEPromptInputView` draws the same composer from `AIEPromptInputData`, when the host does not need slots. Its attach button emits `aiux.composer.attach`:

```swift check
import SwiftUI
import AIUXElements

struct DataComposer: View {
    let onEvent: AIEEventHandler

    var body: some View {
        AIEPromptInputView(
            data: AIEPromptInputData(
                placeholder: "Ask about this repository",
                status: .ready,
                canAttach: true
            ),
            onEvent: onEvent
        )
    }
}
```

### Compose

`AIEPromptInput` takes the draft as a `TextFieldValue` owned by the host. Hardware Enter sends, and Shift+Enter adds a line. Pass the attach button through `tools`.

```kotlin check
import aiux.elements.elements.AIEPromptInput
import aiux.elements.elements.AIEPromptInputAttachButton
import aiux.elements.elements.AIEPromptInputAttachment
import aiux.elements.model.AIEAttachmentData
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.text.input.TextFieldValue

@Composable
fun Composer(send: (String) -> Unit, pickFiles: () -> Unit) {
    var draft by remember { mutableStateOf(TextFieldValue("")) }
    var files by remember { mutableStateOf<List<AIEAttachmentData>>(emptyList()) }

    AIEPromptInput(
        value = draft,
        onValueChange = { draft = it },
        onSend = {
            send(draft.text)
            draft = TextFieldValue("")
        },
        placeholder = "Ask about this repository",
        canSend = draft.text.isNotBlank() || files.isNotEmpty(),
        attachments = {
            files.forEach { file ->
                AIEPromptInputAttachment(file, onRemove = { files = files - file })
            }
        },
        tools = {
            AIEPromptInputAttachButton(onClick = pickFiles)
        },
    )
}
```

### Expo

`AIPromptInput` takes the same data and events as the other elements.

```tsx check
import { View } from "react-native";
import { AIPromptInput } from "@beyond-digital/aiux-expo/elements";
import type { ElementEvent, PromptInputData } from "@beyond-digital/aiux-expo/elements";

declare function sendToBackend(text: string): void;

const composer: PromptInputData = {
  value: "",
  placeholder: "Send a message",
  status: "ready",
  canAttach: false,
};

export function Composer() {
  return (
    <View>
      <AIPromptInput
        data={composer}
        onEvent={(event: ElementEvent) => {
          if (event.action === "aiux.composer.send") sendToBackend(String(event.payload.text ?? ""));
        }}
      />
    </View>
  );
}
```

## Composing with slot components

### Web

On the web, the composer can be built from its parts. `PromptInput` holds the draft and sends it. The textarea, footer, attach button and submit button go inside it.

```tsx check
import type { ElementEvent } from "@beyond-digital/aiux-protocol-types/elements";
import {
  PromptInput,
  PromptInputAttachButton,
  PromptInputFooter,
  PromptInputSubmit,
  PromptInputTextarea,
} from "@beyond-digital/aiux-web/elements";

declare function sendToBackend(text: string): void;

export function CustomComposer() {
  return (
    <PromptInput
      status="ready"
      onEvent={(event: ElementEvent) => {
        if (event.action === "aiux.composer.send") sendToBackend(String(event.payload.text ?? ""));
      }}
    >
      <PromptInputTextarea placeholder="Ask about this repository" />
      <PromptInputFooter>
        <PromptInputAttachButton />
        <PromptInputSubmit />
      </PromptInputFooter>
    </PromptInput>
  );
}
```

## States

| State | What the reader sees |
| --- | --- |
| `ready`, empty | The placeholder. The send button is disabled. |
| `ready`, with text or an attachment | The send button is enabled. Enter sends. |
| `submitted` | The send button shows a spinner. |
| `streaming` | The send button becomes a square Stop button. It emits `aiux.composer.cancel`. |
| `error` | The composer can send again. |
| `disabled` | The text area and buttons are inert. The placeholder can explain why. |
| `canAttach` false | The attach button is not shown. |
| Attachments present | Attachment tiles sit above the text, each with a remove button. |

## Events

| Action | Payload | What the host should do |
| --- | --- | --- |
| `aiux.composer.send` | `text`, `attachmentIds`, `modelId?`, `effortId?` | Send the message. The element clears the draft. |
| `aiux.composer.cancel` | none | Stop the running reply. |
| `aiux.composer.change` | `text` | Optional: follow the draft, for example to enable a save action. |
| `aiux.composer.attach` | none | Open the file picker. |
| `aiux.composer.attachment.remove` | `attachmentId` | Remove the file from the host's list. |
| `aiux.model.select` | `modelId` | Store the model for the next send. |
| `aiux.effort.select` | `effortId` | Store the effort for the next send. |

## Behaviour and accessibility

- Enter sends and Shift+Enter adds a line. Escape clears the draft on the web. Enter does not send while an input method is composing text. On the software keyboard, return adds a line.
- The text area grows up to six lines.
- Pasted or dropped files reach `onFiles` on the web while `canAttach` is true.
- Send emits the haptic on iOS and Android. The draft clears only after send.
- Icon-only buttons (attach, send, stop, remove) have accessible labels.
- Focus shows a ring on the composer container. Keep it visible when you restyle the composer.

### Composer glass on iOS 26 and later

On iOS 26 and later, a composer in a SwiftUI chat or conversation uses Liquid Glass automatically. It floats above the bottom safe area and the keyboard. The send button stays a solid primary button. On iOS 18 to 25, and in builds made with an older Xcode, the composer keeps the solid bordered style. Android and web are unchanged.

To opt out, apply the solid style to the view that contains the composer:

```swift
AIEPromptInputView(data: data).aieComposerStyle(.solid)
```

[Full API reference](../reference/prompt-input.md)
