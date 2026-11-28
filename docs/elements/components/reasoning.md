# Reasoning

Shows a model's reasoning for a reply as one collapsible row: "Thinking" while it streams, then "Thought for Ns" with the text behind it.

## When to use

Use `reasoning` for the reasoning text a model returns alongside a reply.

| Need | Use |
| --- | --- |
| The model's reasoning text | `reasoning` |
| Research steps an agent took, each with results | [`chain-of-thought`](chain-of-thought.md) |
| Steps the agent intends to take | [`plan`](plan.md) |
| A checklist of work items with files | [`task`](task.md) |
| One tool call and its input and output | [`tool`](tool.md) |
| Pages the reply used | [`sources`](sources.md) |

Keep the final answer out of reasoning. Render it as a message.

## Quick start

Each example takes the reasoning data and reports events through `onEvent`. Links in the reasoning text emit `aiux.link.open`.

### Web

```tsx check
import type { ElementEvent, ReasoningData } from "@beyond-digital/aiux-protocol-types/elements";
import { ReasoningView } from "@beyond-digital/aiux-web/elements";

declare function openLink(url: string): void;

const reasoning: ReasoningData = {
  text: "Comparing the two cache strategies. Write-through keeps the cache and the database in step on every save, but it slows each write. Write-behind is faster, though a crash can lose recent updates.",
  streaming: false,
  durationMs: 7300,
};

export function ReplyReasoning() {
  function onEvent(event: ElementEvent) {
    if (event.action === "aiux.link.open") {
      openLink(String(event.payload.url));
    }
  }

  return <ReasoningView data={reasoning} onEvent={onEvent} />;
}
```

### SwiftUI

```swift check
import SwiftUI
import AIUXElements

struct ReplyReasoning: View {
    let openLink: (String) -> Void

    private let reasoning = AIEReasoningData(
        text: "Comparing the two cache strategies. Write-through keeps the cache and the database in step on every save, but it slows each write.",
        streaming: false,
        durationMs: 7_300
    )

    var body: some View {
        AIEReasoningView(data: reasoning) { event in
            guard event.action == "aiux.link.open",
                  case .string(let url)? = event.payload["url"]
            else { return }
            openLink(url)
        }
    }
}
```

### Compose

```kotlin check
import aiux.elements.elements.AIEReasoningView
import aiux.elements.model.AIEReasoningData
import androidx.compose.runtime.Composable
import kotlinx.serialization.json.jsonPrimitive

@Composable
fun ReplyReasoning(openLink: (String) -> Unit) {
    val reasoning = AIEReasoningData(
        text = "Comparing the two cache strategies. Write-through keeps the cache and the database in step on every save, but it slows each write.",
        streaming = false,
        durationMs = 7_300L,
    )

    AIEReasoningView(
        data = reasoning,
        onEvent = { event ->
            if (event.action == "aiux.link.open") {
                event.payload["url"]?.jsonPrimitive?.content?.let(openLink)
            }
        },
    )
}
```

### Expo

```tsx check
import { AIReasoning } from "@beyond-digital/aiux-expo/elements";
import type { ReasoningData } from "@beyond-digital/aiux-expo/elements";

declare function openLink(url: string): void;

const reasoning: ReasoningData = {
  text: "Comparing the two cache strategies. Write-through keeps the cache and the database in step on every save.",
  streaming: true,
};

export function ReplyReasoning() {
  return (
    <AIReasoning
      data={reasoning}
      onEvent={(event) => {
        if (event.action === "aiux.link.open") openLink(String(event.payload.url));
      }}
    />
  );
}
```

While a reply streams, send the growing `text` with `streaming: true`. When the stream ends, send `streaming: false` and the measured `durationMs`. On Expo, `data` is compared by reference, so pass a new object for each change.

## Composing with slot components

Web exposes the parts behind `ReasoningView`. Setting `autoOpen` is how the host chooses the default open state; see [Open state and animation](#open-state-and-animation).

```tsx check
import { Reasoning, ReasoningContent, ReasoningTrigger, Response } from "@beyond-digital/aiux-web/elements";

export function StreamingReasoning({
  text,
  streaming,
  durationMs,
}: {
  text: string;
  streaming: boolean;
  durationMs?: number;
}) {
  return (
    <Reasoning streaming={streaming} durationMs={durationMs} autoOpen={false}>
      <ReasoningTrigger />
      <ReasoningContent>
        <Response streaming={streaming}>{text}</Response>
      </ReasoningContent>
    </Reasoning>
  );
}
```

Compose has a composable form that takes a title and a content lambda:

```kotlin check
import aiux.elements.elements.AIEReasoning
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable

@Composable
fun StreamingReasoning(text: String, streaming: Boolean) {
    AIEReasoning(
        title = if (streaming) "Thinking" else "Thought",
        streaming = streaming,
        autoOpen = false,
    ) {
        Text(text)
    }
}
```

SwiftUI and Expo have no public slot views for reasoning. Use `AIEReasoningView` on SwiftUI and `AIReasoning` on Expo.

## Open state and animation

**Default open rules.** While the reasoning streams, the block is open. When it finishes, it closes. A `defaultOpen` value in the data replaces this rule: `defaultOpen: true` opens a finished block, and `defaultOpen: false` keeps a streaming block closed. Web's `autoOpen` and Compose's `autoOpen` do the same for the composable forms.

**The reader's choice wins.** Once the reader opens or closes the block, automatic changes no longer move it. No view exposes a controlled open prop, so the host cannot force the block open or closed after that. To reset it for a new reply, give the view a new identity: a new `key` on web, `.id(...)` on SwiftUI, or a new `key(...)` block in Compose.

**Animation.** Opening takes 200 ms and closing takes 160 ms, both ease-out. Height and content opacity animate together, and the chevron rotates in the same time. Content that is open on first render appears without animation. Text that grows while the block is open resizes at once, without animating. Automatic open and close (for example when reasoning finishes) animate the same as a press.

Reduced motion in the system settings makes every change instant. Apps can also change the timing:

```css
:root {
  --aie-collapse-open: 0ms;
  --aie-collapse-close: 0ms;
}
```

```swift check
import SwiftUI
import AIUXElements

struct InstantReasoning: View {
    let reasoning: AIEReasoningData

    var body: some View {
        AIEReasoningView(data: reasoning)
            .aieMotion(.none)
    }
}

struct SlowerReasoning: View {
    let reasoning: AIEReasoningData

    var body: some View {
        AIEReasoningView(data: reasoning)
            .aieMotion(AIEMotionSettings(collapseOpen: 0.3, collapseClose: 0.2))
    }
}
```

```kotlin check
import aiux.elements.elements.AIEReasoningView
import aiux.elements.model.AIEReasoningData
import aiux.elements.theme.AIEMotionSettings
import aiux.elements.theme.AIETheme
import androidx.compose.runtime.Composable

@Composable
fun InstantReasoning(reasoning: AIEReasoningData) {
    AIETheme(motion = AIEMotionSettings.None) {
        AIEReasoningView(data = reasoning)
    }
}

@Composable
fun SlowerReasoning(reasoning: AIEReasoningData) {
    AIETheme(motion = AIEMotionSettings(collapseOpen = 300, collapseClose = 250)) {
        AIEReasoningView(data = reasoning)
    }
}
```

Expo element views use the native motion, and `theme.motion` does not apply to them. Only colours and the colour scheme apply to element views.

## States

| State | Data | What the reader sees |
| --- | --- | --- |
| Thinking, no text yet | `text: ""`, `streaming: true` | A plain "Thinking" line with a spinner. Not collapsible. |
| Streaming with text | `streaming: true` | "Thinking" with a spinner. Open, and the text grows. |
| Finished with duration | `streaming: false`, `durationMs: 7300` | "Thought for 7s" with a check. Closed. |
| Finished without duration | `streaming: false` | "Thought" with a check. Closed. |
| Very short | `durationMs: 400` | "Thought for 1s". Durations round to whole seconds, with a minimum of 1. |
| No text, not streaming | `text: ""`, `streaming: false` | Nothing is rendered. |

## Events

| Action | Payload | What the host should do |
| --- | --- | --- |
| `aiux.link.open` | `url`, `messageId?`, `partId?` | A link in the reasoning text was pressed. Check that `url` is an `http` or `https` address before opening it. |

The element emits no other events. Use `messageId` and `partId` to find the message when chat sends them.

## Behaviour and accessibility

- The trigger reads as a button with its expanded state. The status is spoken: "Thinking" or "Thought for Ns".
- The state is shown by icon and words as well as colour. The spinner means streaming; the check means finished.
- Reasoning text is markdown in muted type. Unfinished markdown while streaming does not show raw markers.
- Remote images in the text are not loaded automatically. They appear as links with their alt text.
- Motion follows reduced motion. Touch targets are at least 44 pt on Apple platforms and 48 dp on Android.
- The element is not interactive while closing, so a closed block is not read by screen readers.

Reference: [Reasoning API](../reference/reasoning.md).
