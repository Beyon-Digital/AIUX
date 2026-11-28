# Context

Shows how much of the model's context window a conversation uses, as an outline button. Opening it shows the token counts, a meter and, when the host has them, the input, output, reasoning and cached tokens and the cost.

## When to use

Use `context` next to a conversation or a composer when the reader needs to know how close the session is to the model's limit, or what it has cost so far.

| Need | Use |
| --- | --- |
| Token use against the context window, with optional cost | `context` |
| Usage for one message | `message` (footer) |
| The model choice | `model-selector` |

The host computes the token counts and the cost. The element only formats them.

## Quick start

The context view emits no events. It is read-only, so there is no `onEvent` to handle.

### Web

```tsx check
import type { ContextData } from "@beyond-digital/aiux-protocol-types/elements";
import { ContextView } from "@beyond-digital/aiux-web/elements";

const usage: ContextData = {
  usedTokens: 12300,
  maxTokens: 200000,
  inputTokens: 9800,
  outputTokens: 2100,
  reasoningTokens: 400,
  cachedTokens: 6500,
  costUsd: 0.0421,
  modelId: "claude-sonnet-4-5",
};

export function SessionUsage({ data = usage }: { data?: ContextData }) {
  return <ContextView data={data} />;
}
```

### SwiftUI

```swift check
import SwiftUI
import AIUXElements

struct SessionUsage: View {
    static let sample = AIEContextData(
        usedTokens: 12_300,
        maxTokens: 200_000,
        inputTokens: 9_800,
        outputTokens: 2_100,
        reasoningTokens: 400,
        cachedTokens: 6_500,
        costUsd: 0.0421,
        modelId: "claude-sonnet-4-5"
    )

    let usage: AIEContextData

    var body: some View {
        AIEContextView(data: usage)
    }
}
```

### Compose

```kotlin check
import aiux.elements.elements.AIEContextView
import aiux.elements.model.AIEContextData
import androidx.compose.runtime.Composable

private val sampleUsage = AIEContextData(
    usedTokens = 12_300,
    maxTokens = 200_000,
    inputTokens = 9_800,
    outputTokens = 2_100,
    reasoningTokens = 400,
    cachedTokens = 6_500,
    costUsd = 0.0421,
    modelId = "claude-sonnet-4-5",
)

@Composable
fun SessionUsage(data: AIEContextData = sampleUsage) {
    AIEContextView(data = data)
}
```

### Expo

```tsx check
import { AIContext } from "@beyond-digital/aiux-expo/elements";
import type { ContextData } from "@beyond-digital/aiux-expo/elements";

const nearLimit: ContextData = {
  usedTokens: 183500,
  maxTokens: 200000,
  inputTokens: 170200,
  outputTokens: 13300,
};

export function NearLimitUsage() {
  return <AIContext data={nearLimit} />;
}
```

## Composing with slot components

Web and Compose expose the trigger and the card as parts. SwiftUI and Expo offer only the data view.

Web builds its own trigger and card from `getContextPresentation`, so the title, the compact counts and the detail rows match the data view:

```tsx check
import type { ContextData } from "@beyond-digital/aiux-protocol-types/elements";
import {
  Context,
  ContextContent,
  ContextTrigger,
  getContextPresentation,
} from "@beyond-digital/aiux-web/elements";

export function UsageCard({ data }: { data: ContextData }) {
  const { title, used, max, percent, rows } = getContextPresentation(data);

  return (
    <Context>
      <ContextTrigger>{title}</ContextTrigger>
      <ContextContent>
        <p>
          {used} of {max} ({percent}%)
        </p>
        <dl>
          {rows.map((row) => (
            <div key={row.label}>
              <dt>{row.label}</dt>
              <dd>{row.value}</dd>
            </div>
          ))}
        </dl>
      </ContextContent>
    </Context>
  );
}
```

Compose builds the same button with `AIEContext` and fills the card with `AIEContextContent`:

```kotlin check
import aiux.elements.elements.AIEContext
import aiux.elements.elements.AIEContextContent
import aiux.elements.elements.AIEContextRow
import androidx.compose.runtime.Composable

@Composable
fun UsageCard() {
    AIEContext(title = "38% context") {
        AIEContextContent(
            used = "76K",
            max = "200K",
            percent = 38,
            rows = listOf(
                AIEContextRow(label = "Input", value = "62K"),
                AIEContextRow(label = "Output", value = "14K"),
            ),
        )
    }
}
```

## Open and closed defaults

- The card is closed until the reader opens it.
- On web the card opens on hover or when the trigger takes keyboard focus, with no delay.
- On SwiftUI the card is a popover, or a sheet on iPhone, opened by a tap. Compose's trigger opens the card in the same way. Opening and closing follow the platform's own motion.
- The element has no open state of its own in the data, so there is nothing to set for a default.

## States

| State | Data | What the reader sees |
| --- | --- | --- |
| Empty | `usedTokens: 0` | "0% context". Counts show 0. |
| Typical | `usedTokens: 12300`, `maxTokens: 200000` | "6% context". Used and max shown in compact form, such as "12.3K" and "200K". |
| Near the limit | `usedTokens: 183500`, `maxTokens: 200000` | "92% context". The meter fills to that share. |
| With cost | `costUsd` set | A cost row in the card. |
| Without cost | `costUsd` absent | No cost row. Other rows show only when their data is present. |
| Zero count | `cachedTokens: 0` | The row shows, with 0. Only absent values are hidden. |

The percentage is the used count divided by the maximum, rounded to a whole number and kept between 0 and 100.

## Events

| Action | Payload | What the host should do |
| --- | --- | --- |
| None | | The context view emits no events. |

## Behaviour and accessibility

- The trigger is a button whose text states the percentage, so the value is read without the meter.
- The meter has an accessible label, "Context used", and its value is the percentage.
- Token counts are shown in compact form, such as "12.3K". Keep the exact numbers in the host if it needs them elsewhere.
- Web labels the rows Input, Output, Reasoning, Cached and Cost. The cost row formats `costUsd` as US dollars. The host decides when a cost is known.
- Touch targets are at least 44 pt on Apple platforms and 48 dp on Android.

Reference: [Context API](../reference/context.md).
