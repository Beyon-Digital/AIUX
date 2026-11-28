# Suggestion

A horizontal row of outline buttons that offer follow-up prompts; pressing one sends its prompt.

[Data and API reference](../reference/suggestion.md) · [All elements](../README.md)

## When to use

Use `suggestion` to offer one-tap follow-ups after an answer or as starting prompts above a composer. Inside a [`chat`](chat.md), a suggestion part in the latest message shows above the composer, so you rarely place this element yourself. Use [`prompt-input`](prompt-input.md) when the reader writes their own prompt.

Each suggestion has a short `label` for the button and an optional `prompt` to send. Without a `prompt`, the label is sent.

## Quick start

### Web

`SuggestionView` draws the row. Pressing a suggestion emits `aiux.suggestion.select` with its `prompt`, or its label when there is no prompt.

```tsx check
import type { ElementEvent, SuggestionData } from "@beyond-digital/aiux-protocol-types/elements";
import { SuggestionView } from "@beyond-digital/aiux-web/elements";

declare function sendToBackend(text: string): void;

const followUps: SuggestionData = {
  suggestions: [
    { id: "sg1", label: "Explain this error", prompt: "Explain the error in the last test run and suggest a fix." },
    { id: "sg2", label: "Write a test", prompt: "Write unit tests for the parser module." },
    { id: "sg3", label: "Summarise the diff", prompt: "Summarise the changes in this branch for a pull request description." },
  ],
};

export function FollowUps() {
  return (
    <SuggestionView
      data={followUps}
      onEvent={(event: ElementEvent) => {
        if (event.action === "aiux.suggestion.select") sendToBackend(String(event.payload.prompt ?? ""));
      }}
    />
  );
}
```

### SwiftUI

`AIESuggestionView` draws the row of outline buttons. It renders nothing when the list is empty.

```swift check
import SwiftUI
import AIUXElements

struct FollowUps: View {
    static let followUps = AIESuggestionData(
        suggestions: [
            AIESuggestionItemData(
                id: "sg1",
                label: "Explain this error",
                prompt: "Explain the error in the last test run and suggest a fix."
            ),
            AIESuggestionItemData(
                id: "sg2",
                label: "Write a test",
                prompt: "Write unit tests for the parser module."
            ),
            AIESuggestionItemData(id: "sg3", label: "Show the last deploy log for staging"),
        ]
    )

    let onEvent: AIEEventHandler

    var body: some View {
        AIESuggestionView(data: FollowUps.followUps, onEvent: onEvent)
    }
}
```

### Compose

`AIESuggestionView` draws the data. Its items scroll sideways, and the edges fade only where more content is hidden.

```kotlin check
import aiux.elements.elements.AIESuggestionView
import aiux.elements.foundation.AIEEvent
import aiux.elements.model.AIESuggestionData
import aiux.elements.model.AIESuggestionItemData
import androidx.compose.runtime.Composable

val followUps = AIESuggestionData(
    suggestions = listOf(
        AIESuggestionItemData(
            id = "sg1",
            label = "Explain this error",
            prompt = "Explain the error in the last test run and suggest a fix.",
        ),
        AIESuggestionItemData(id = "sg2", label = "Write a test", prompt = "Write unit tests for the parser module."),
        AIESuggestionItemData(id = "sg3", label = "Show the last deploy log for staging"),
    ),
)

@Composable
fun FollowUps(onEvent: (AIEEvent) -> Unit) {
    AIESuggestionView(data = followUps, onEvent = onEvent)
}
```

### Expo

`AISuggestion` takes the same data and events.

```tsx check
import { View } from "react-native";
import { AISuggestion } from "@beyond-digital/aiux-expo/elements";
import type { ElementEvent, SuggestionData } from "@beyond-digital/aiux-expo/elements";

declare function sendToBackend(text: string): void;

const followUps: SuggestionData = {
  suggestions: [{ id: "sg1", label: "Write a test", prompt: "Write unit tests for the parser module." }],
};

export function FollowUps() {
  return (
    <View>
      <AISuggestion
        data={followUps}
        onEvent={(event: ElementEvent) => {
          if (event.action === "aiux.suggestion.select") sendToBackend(String(event.payload.prompt ?? ""));
        }}
      />
    </View>
  );
}
```

## Composing with slot components

### Web

`Suggestions` is the row and `Suggestion` is one button. Use them when each button needs its own handler or when the row sits in your own layout.

```tsx check
import { Suggestion, Suggestions } from "@beyond-digital/aiux-web/elements";

declare function sendToBackend(text: string): void;

export function FollowUps() {
  return (
    <Suggestions>
      <Suggestion onClick={() => sendToBackend("Write unit tests for the parser module.")}>Write a test</Suggestion>
      <Suggestion onClick={() => sendToBackend("Find unused exports in the shared package.")}>Find dead code</Suggestion>
    </Suggestions>
  );
}
```

### Compose

`AIESuggestions` is the scrolling row, and `AIESuggestion` is one outline button sized to its label.

```kotlin check
import aiux.elements.elements.AIESuggestion
import aiux.elements.elements.AIESuggestions
import androidx.compose.runtime.Composable

@Composable
fun FollowUps(onSelect: (String) -> Unit) {
    AIESuggestions {
        AIESuggestion(
            label = "Write a test",
            onClick = { onSelect("Write unit tests for the parser module.") },
        )
        AIESuggestion(
            label = "Find dead code",
            onClick = { onSelect("Find unused exports in the shared package.") },
        )
    }
}
```

## States

| State | What the reader sees |
| --- | --- |
| Several suggestions | One row of outline buttons. The row scrolls sideways. |
| Edge with more content | A fade on that edge only. |
| Edge with nothing more | No fade. |
| Long label | The button keeps its width, so the row scrolls rather than squeezing buttons. |
| No suggestions | Nothing is drawn. |
| Unicode labels | Labels show as written. |

## Events

| Action | Payload | What the host should do |
| --- | --- | --- |
| `aiux.suggestion.select` | `suggestionId`, `prompt`, `messageId?`, `partId?` | Send `prompt` as the next message. The prompt is the label when the suggestion has no prompt. |

## Behaviour and accessibility

- Buttons do not shrink, so the row scrolls instead of cramming labels.
- The scrollbar is hidden. The row can be scrolled sideways.
- Touch targets are at least 44 pt on Apple platforms and 48 dp on Android.

[Full API reference](../reference/suggestion.md)
