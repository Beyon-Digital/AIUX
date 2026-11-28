# Checkpoint

A separator in the transcript that marks a saved point, with a Restore button.

[Data and API reference](../reference/checkpoint.md) · [All elements](../README.md)

## When to use

Use `checkpoint` to mark a point the reader may want to return to, such as before a large change the agent is about to make. Inside a [`chat`](chat.md), a `checkpoint` part draws it in the transcript. Use a plain divider for ordinary breaks between messages.

Pressing Restore emits `aiux.checkpoint.restore` with the checkpoint's `id`. The element does not restore anything; the host does.

## Quick start

### Web

`CheckpointView` draws the separator and the Restore button. The data is an `id` and a `label`.

```tsx check
import type { CheckpointData, ElementEvent } from "@beyond-digital/aiux-protocol-types/elements";
import { CheckpointView } from "@beyond-digital/aiux-web/elements";

declare function restoreCheckpoint(checkpointId: string): void;

const checkpoint: CheckpointData = {
  id: "cp-01",
  label: "Before refactoring the auth module",
};

export function Marker() {
  return (
    <CheckpointView
      data={checkpoint}
      onEvent={(event: ElementEvent) => {
        if (event.action === "aiux.checkpoint.restore") restoreCheckpoint(String(event.payload.checkpointId ?? ""));
      }}
    />
  );
}
```

### SwiftUI

`AIECheckpointView` draws the separator. Its `onEvent` receives `aiux.checkpoint.restore`.

```swift check
import SwiftUI
import AIUXElements

struct Marker: View {
    let onEvent: AIEEventHandler

    var body: some View {
        AIECheckpointView(
            data: AIECheckpointData(id: "cp-01", label: "Before refactoring the auth module"),
            onEvent: onEvent
        )
    }
}
```

### Compose

`AIECheckpointView` is the data view. `AIECheckpoint` takes the label and an `onRestore` callback directly.

```kotlin check
import aiux.elements.elements.AIECheckpoint
import aiux.elements.elements.AIECheckpointView
import aiux.elements.foundation.AIEEvent
import aiux.elements.model.AIECheckpointData
import androidx.compose.runtime.Composable

@Composable
fun Marker(onEvent: (AIEEvent) -> Unit) {
    AIECheckpointView(
        data = AIECheckpointData(id = "cp-01", label = "Before refactoring the auth module"),
        onEvent = onEvent,
    )
}

@Composable
fun MarkerWithCallback(onRestore: () -> Unit) {
    AIECheckpoint(label = "Before refactoring the auth module", onRestore = onRestore)
}
```

### Expo

`AICheckpoint` takes the same data and events.

```tsx check
import { View } from "react-native";
import { AICheckpoint } from "@beyond-digital/aiux-expo/elements";
import type { CheckpointData, ElementEvent } from "@beyond-digital/aiux-expo/elements";

declare function restoreCheckpoint(checkpointId: string): void;

const checkpoint: CheckpointData = { id: "cp-01", label: "Before refactoring the auth module" };

export function Marker() {
  return (
    <View>
      <AICheckpoint
        data={checkpoint}
        onEvent={(event: ElementEvent) => {
          if (event.action === "aiux.checkpoint.restore") restoreCheckpoint(String(event.payload.checkpointId ?? ""));
        }}
      />
    </View>
  );
}
```

## States

| State | What the reader sees |
| --- | --- |
| Default | A separator with a bookmark icon, the label, and an outline "Restore" button. |
| Long label | The label truncates on one line. The Restore button stays visible. |
| Narrow width | The label truncates first, so the button is not pushed off screen. |
| Unicode label | The label shows as written. |

## Events

| Action | Payload | What the host should do |
| --- | --- | --- |
| `aiux.checkpoint.restore` | `checkpointId`, `messageId?`, `partId?` | Restore the conversation and workspace to this point. Ask for confirmation first if the restore discards later work. |

## Behaviour and accessibility

- The bookmark icon is decorative and hidden from assistive technology. The label and the Restore button carry the meaning.
- The Restore button is labelled "Restore" in its text, so it does not rely on an icon. On the web it also has a tooltip, "Restore to this point".
- Touch targets are at least 44 pt on Apple platforms and 48 dp on Android.

[Full API reference](../reference/checkpoint.md)
