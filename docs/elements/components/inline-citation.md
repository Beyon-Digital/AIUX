# Inline citation

A sentence followed by a small button that names its source, with the sources in a popover or sheet.

[Data and API reference](../reference/inline-citation.md) · [All elements](../README.md)

## When to use

Use `inline-citation` when one sentence needs its source next to it. Inside a message, write the link as `aiux-cite:<id>` in the markdown and pass the sources to the message, so the citation appears where the link is. Use [`sources`](../README.md) for a list of all sources at the end of an answer, and [`message`](message.md) or [`chat`](chat.md) for a whole reply.

The button shows the first source's host name, with "+N" when there are more sources.

## Quick start

### Web

`InlineCitationView` takes the sentence and its sources. Opening a source emits `aiux.citation.open` with the source's `url`. On the web, the link label says it opens in a new tab.

```tsx check
import type { ElementEvent, InlineCitationData } from "@beyond-digital/aiux-protocol-types/elements";
import { InlineCitationView } from "@beyond-digital/aiux-web/elements";

declare function trackSourceOpen(sourceId: string): void;

const citation: InlineCitationData = {
  text: "Retries with exponential backoff reduce load during outages, and jitter prevents clients from retrying in lockstep.",
  sources: [
    {
      id: "s1",
      url: "https://aws.example-cloud.dev/architecture/backoff-and-jitter",
      title: "Backoff and jitter",
    },
    {
      id: "s2",
      url: "https://blog.example-eng.io/retries-at-scale",
      quote: "Without jitter, thousands of clients retry at the same instant and overload the service again.",
    },
  ],
};

export function CitedAnswer() {
  function onEvent(event: ElementEvent) {
    if (event.action === "aiux.citation.open") trackSourceOpen(String(event.payload.sourceId ?? ""));
  }

  return <InlineCitationView data={citation} onEvent={onEvent} />;
}
```

### SwiftUI

`AIEInlineCitationView` draws the sentence with its button on the same line when both fit.

```swift check
import SwiftUI
import AIUXElements

struct CitedAnswer: View {
    static let citation = AIEInlineCitationData(
        text: "Edge functions limit request bodies to 1 MB.",
        sources: [
            AIESourceData(
                id: "s1",
                url: "https://docs.example-runtime.dev/functions/limits",
                title: "Function limits",
                quote: "Request bodies larger than 1 MB are rejected with a 413 status."
            ),
        ]
    )

    let onEvent: AIEEventHandler

    var body: some View {
        AIEInlineCitationView(data: CitedAnswer.citation, onEvent: onEvent)
    }
}
```

### Compose

`AIEInlineCitationView` is the data view. It renders nothing without text or sources.

```kotlin check
import aiux.elements.elements.AIEInlineCitationView
import aiux.elements.foundation.AIEEvent
import aiux.elements.model.AIEInlineCitationData
import aiux.elements.model.AIESourceData
import androidx.compose.runtime.Composable

val citation = AIEInlineCitationData(
    text = "Edge functions limit request bodies to 1 MB.",
    sources = listOf(
        AIESourceData(
            id = "s1",
            url = "https://docs.example-runtime.dev/functions/limits",
            title = "Function limits",
            quote = "Request bodies larger than 1 MB are rejected with a 413 status.",
        ),
    ),
)

@Composable
fun CitedAnswer(onEvent: (AIEEvent) -> Unit) {
    AIEInlineCitationView(data = citation, onEvent = onEvent)
}
```

### Expo

`AIInlineCitation` takes the same data and events.

```tsx check
import { View } from "react-native";
import { AIInlineCitation } from "@beyond-digital/aiux-expo/elements";
import type { ElementEvent, InlineCitationData } from "@beyond-digital/aiux-expo/elements";

declare function openSource(url: string): void;

const citation: InlineCitationData = {
  text: "Edge functions limit request bodies to 1 MB.",
  sources: [{ id: "s1", url: "https://docs.example-runtime.dev/functions/limits", title: "Function limits" }],
};

export function CitedAnswer() {
  return (
    <View>
      <AIInlineCitation
        data={citation}
        onEvent={(event: ElementEvent) => {
          if (event.action === "aiux.citation.open") openSource(String(event.payload.url ?? ""));
        }}
      />
    </View>
  );
}
```

## Composing with slot components

Use the slots to place the button in a line of your own text.

### SwiftUI

```swift check
import SwiftUI
import AIUXElements

struct CitedSentence: View {
    let sources: [AIESourceData]
    let onOpen: (AIESourceData) -> Void

    var body: some View {
        HStack(spacing: 4) {
            Text("Retries back off exponentially.")
            AIEInlineCitation(sources: sources, onOpen: onOpen)
        }
    }
}
```

### Compose

```kotlin check
import aiux.elements.elements.AIEInlineCitation
import aiux.elements.model.AIESourceData
import androidx.compose.foundation.layout.Row
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment

@Composable
fun CitedSentence(sources: List<AIESourceData>, onOpen: (AIESourceData) -> Unit) {
    Row(verticalAlignment = Alignment.CenterVertically) {
        Text("Retries back off exponentially.")
        AIEInlineCitation(sources = sources, onOpen = onOpen)
    }
}
```

## States

| State | What the reader sees |
| --- | --- |
| One source | The button shows the source's host name. |
| Several sources | The button shows the first host name and "+N", for example "aws.example-cloud.dev +1". |
| Source without a title | The popover shows the host name in place of the title. |
| Source with a quote | The quote shows as a blockquote under the source. |
| No sources | Nothing is drawn. |
| Sentence missing | The button shows on its own. |

Opened, the popover (web and Compose) or sheet on compact width (SwiftUI, Compose) lists each source: its title, its host, and its quote when present.

## Events

| Action | Payload | What the host should do |
| --- | --- | --- |
| `aiux.citation.open` | `sourceId`, `url`, `messageId?`, `partId?` | Open `url`, or show the source in the host's own viewer. The host opens the link. |

## Behaviour and accessibility

- The link label includes "opens in a new tab" on the web, so the reader knows it leaves the page.
- Each source's title is the button that opens it. The host name is shown for reference.
- The trigger is a small button with a visible label, so it does not rely on colour or an icon alone.
- The Compose button keeps a 48 dp touch target, even though it takes only its visual height inside a line of text.
- In a list of all sources, the `sources` element deduplicates by URL.

[Full API reference](../reference/inline-citation.md)
