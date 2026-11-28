# Sources

Lists the web pages or documents a reply used, as one collapsed row that reads "Used N sources" and opens to show each source.

## When to use

Use `sources` for the sources behind a whole reply. It sits under the message, so the reader can see what the answer drew on.

| Need | Use |
| --- | --- |
| The sources for a whole reply | `sources` |
| A citation attached to one sentence, with a quote | [`inline-citation`](../reference/inline-citation.md) |
| The pages an agent searched or read along the way | [`chain-of-thought`](chain-of-thought.md) |
| A file tree or repository listing | [`file-tree`](../reference/file-tree.md) |

## Quick start

Each source has an `id`, a `url`, and optionally a `title`. A row shows the title, or the host name when there is no title. The element emits `aiux.citation.open` when a row is pressed.

### Web

```tsx check
import type { ElementEvent, SourcesData } from "@beyond-digital/aiux-protocol-types/elements";
import { SourcesView } from "@beyond-digital/aiux-web/elements";

declare function recordSourceOpened(sourceId: string): void;

const sources: SourcesData = {
  sources: [
    { id: "s1", url: "https://docs.example-runtime.dev/guides/caching", title: "Caching guide" },
    { id: "s2", url: "https://blog.example-eng.io/cache-invalidation", title: "Cache invalidation in practice" },
    { id: "s3", url: "https://wiki.example-corp.net/platform/redis-ttl" },
  ],
  defaultOpen: false,
};

export function ReplySources() {
  function onEvent(event: ElementEvent) {
    if (event.action === "aiux.citation.open") {
      recordSourceOpened(String(event.payload.sourceId));
    }
  }

  return <SourcesView data={sources} onEvent={onEvent} />;
}
```

### SwiftUI

```swift check
import SwiftUI
import AIUXElements

struct ReplySources: View {
    let openSource: (String) -> Void

    private let sources = AIESourcesData(
        sources: [
            AIESourceData(id: "s1", url: "https://docs.example-runtime.dev/guides/caching", title: "Caching guide"),
            AIESourceData(
                id: "s2",
                url: "https://blog.example-eng.io/cache-invalidation",
                title: "Cache invalidation in practice"
            ),
            AIESourceData(id: "s3", url: "https://wiki.example-corp.net/platform/redis-ttl"),
        ],
        defaultOpen: false
    )

    var body: some View {
        AIESourcesView(data: sources) { event in
            guard event.action == "aiux.citation.open",
                  case .string(let url)? = event.payload["url"]
            else { return }
            openSource(url)
        }
    }
}
```

### Compose

```kotlin check
import aiux.elements.elements.AIESourcesView
import aiux.elements.model.AIESourceData
import aiux.elements.model.AIESourcesData
import androidx.compose.runtime.Composable
import kotlinx.serialization.json.jsonPrimitive

@Composable
fun ReplySources(openSource: (String) -> Unit) {
    val sources = AIESourcesData(
        sources = listOf(
            AIESourceData(id = "s1", url = "https://docs.example-runtime.dev/guides/caching", title = "Caching guide"),
            AIESourceData(
                id = "s2",
                url = "https://blog.example-eng.io/cache-invalidation",
                title = "Cache invalidation in practice",
            ),
            AIESourceData(id = "s3", url = "https://wiki.example-corp.net/platform/redis-ttl"),
        ),
        defaultOpen = false,
    )

    AIESourcesView(
        data = sources,
        onEvent = { event ->
            if (event.action == "aiux.citation.open") {
                event.payload["url"]?.jsonPrimitive?.content?.let(openSource)
            }
        },
    )
}
```

### Expo

```tsx check
import { AISources } from "@beyond-digital/aiux-expo/elements";
import type { ElementEvent, SourcesData } from "@beyond-digital/aiux-expo/elements";

declare function openSource(url: string): void;

const sources: SourcesData = {
  sources: [
    { id: "s1", url: "https://docs.example-runtime.dev/guides/caching", title: "Caching guide" },
    { id: "s2", url: "https://blog.example-eng.io/cache-invalidation", title: "Cache invalidation in practice" },
  ],
};

export function ReplySources() {
  return (
    <AISources
      data={sources}
      onEvent={(event: ElementEvent) => {
        if (event.action === "aiux.citation.open") openSource(String(event.payload.url));
      }}
    />
  );
}
```

Expo compares `data` by reference, so pass a new object when the list changes.

## Composing with slot components

On web, `Sources` takes a trigger that shows the count and a content area of `Source` rows. Each `Source` is a link that opens its URL in a new tab.

```tsx check
import { Source, SourcesContent, SourcesTrigger, Sources } from "@beyond-digital/aiux-web/elements";

export function ReplySourceList() {
  return (
    <Sources>
      <SourcesTrigger count={2} />
      <SourcesContent>
        <Source source={{ id: "s1", url: "https://docs.example-runtime.dev/guides/caching", title: "Caching guide" }} />
        <Source source={{ id: "s2", url: "https://blog.example-eng.io/cache-invalidation" }} />
      </SourcesContent>
    </Sources>
  );
}
```

On Compose, `AIESources` takes the title, which you build from the count, and `AIESourceRow` rows in its content:

```kotlin check
import aiux.elements.elements.AIESourceRow
import aiux.elements.elements.AIESources
import androidx.compose.runtime.Composable

@Composable
fun ReplySourceList(openSource: (String) -> Unit) {
    AIESources(title = "Used 2 sources") {
        AIESourceRow(
            title = "Caching guide",
            onClick = { openSource("https://docs.example-runtime.dev/guides/caching") },
        )
        AIESourceRow(
            title = "Cache invalidation in practice",
            onClick = { openSource("https://blog.example-eng.io/cache-invalidation") },
        )
    }
}
```

SwiftUI has no public slot view for sources; use `AIESourcesView`. Expo does not expose slot components.

## Open state and animation

Sources are closed when the reply arrives. Set `defaultOpen: true` on the data, or `autoOpen` on web, to open them by default. On Compose, `AIESources` opens only when `defaultOpen` is set.

The reader's toggle wins. Once the reader opens or closes the list, later updates do not change it. To show sources for a new reply with the default state, give the view a new identity (a new `key` on web, `.id(...)` on SwiftUI, or a new `key(...)` block in Compose).

The list uses the collapsible motion: 200 ms to open and 160 ms to close, both ease-out, with the chevron rotating in the same time. See [Reasoning](reasoning.md#open-state-and-animation) for the settings that change this.

## States

| State | Data | What the reader sees |
| --- | --- | --- |
| Several sources | three entries | "Used 3 sources", closed. |
| One source | one entry | "Used 1 source", singular. |
| Duplicate URLs | the same `url` twice | One row. The first source with that URL is kept. |
| Missing title | no `title` | The host name of the URL is the row label. |
| No sources | `sources: []` | Nothing is rendered. |
| Open | reader opens the list | One row per source: globe icon, label, and an arrow that says it leaves the app. |

The `quote` field is not shown in a sources row. Use [`inline-citation`](../reference/inline-citation.md) to show a quote next to the sentence it supports.

## Events

| Action | Payload | What the host should do |
| --- | --- | --- |
| `aiux.citation.open` | `sourceId`, `url`, `messageId?`, `partId?` | Open `url` on SwiftUI, Compose and Expo, after checking that it is an `http` or `https` address. On web the row is a link, so it already opens in a new tab; use the event for logging. |

## Behaviour and accessibility

- Each row is a link on web. Its accessible name includes "opens in a new tab".
- The trigger reads as a button with its expanded state, and the count is spoken.
- The globe and arrow icons are decorative and hidden from screen readers.
- Touch targets meet the platform minimums: 44 pt on Apple platforms and 48 dp on Android.
- The list is not interactive while closing, so its rows are not read by screen readers then.

Reference: [Sources API](../reference/sources.md).
