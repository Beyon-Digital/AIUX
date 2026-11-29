# Queue

Shows a list of work items as two collapsible sections: items still to do, and items completed.

## When to use

Use `queue` for a checklist of work that changes while a run is in progress, such as items an agent has queued and is working through.

| Need | Use |
| --- | --- |
| Work items that start, progress and finish | `queue` |
| Steps the agent intends to take, with a summary | `plan` |
| Research steps with their results | `chain-of-thought` |
| Work items that show file names or search steps | `task` |

The queue holds no state of its own. The host keeps the items and sends the whole list each time something changes.

## Quick start

The queue emits no events, so there is no `onEvent` to handle. Pass the host's current items and the streaming flag.

### Web

```tsx check
import type { QueueData } from "@beyond-digital/aiux-protocol-types/elements";
import { QueueView } from "@beyond-digital/aiux-web/elements";

const sample: QueueData = {
  streaming: true,
  items: [
    { id: "q1", title: "Update the README install steps", status: "completed" },
    {
      id: "q2",
      title: "Fix the flaky checkout test",
      status: "in_progress",
      description: "Pins the clock so the expiry check is stable.",
    },
    { id: "q3", title: "Add the CSV export button", status: "pending" },
  ],
};

export function AgentQueue({ data = sample }: { data?: QueueData }) {
  return <QueueView data={data} />;
}
```

### SwiftUI

```swift check
import SwiftUI
import AIUXElements

struct AgentQueue: View {
    static let sample: [AIEQueueItemData] = [
        AIEQueueItemData(id: "q1", title: "Update the README install steps", status: .completed),
        AIEQueueItemData(
            id: "q2",
            title: "Fix the flaky checkout test",
            status: .inProgress,
            description: "Pins the clock so the expiry check is stable."
        ),
        AIEQueueItemData(id: "q3", title: "Add the CSV export button", status: .pending),
    ]

    let items: [AIEQueueItemData]
    let streaming: Bool

    var body: some View {
        AIEQueueView(data: AIEQueueData(items: items, streaming: streaming))
    }
}
```

### Compose

```kotlin check
import aiux.elements.elements.AIEQueueView
import aiux.elements.model.AIEQueueData
import aiux.elements.model.AIEQueueItemData
import aiux.elements.model.AIEQueueItemStatus
import androidx.compose.runtime.Composable

private val sampleItems = listOf(
    AIEQueueItemData(id = "q1", title = "Update the README install steps", status = AIEQueueItemStatus.COMPLETED),
    AIEQueueItemData(
        id = "q2",
        title = "Fix the flaky checkout test",
        status = AIEQueueItemStatus.IN_PROGRESS,
        description = "Pins the clock so the expiry check is stable.",
    ),
    AIEQueueItemData(id = "q3", title = "Add the CSV export button"),
)

@Composable
fun AgentQueue(items: List<AIEQueueItemData> = sampleItems, streaming: Boolean = true) {
    AIEQueueView(data = AIEQueueData(items = items, streaming = streaming))
}
```

### Expo

```tsx check
import { AIQueue } from "@beyond-digital/aiux-expo/elements";
import type { QueueData } from "@beyond-digital/aiux-expo/elements";

const sample: QueueData = {
  streaming: false,
  items: [
    { id: "q1", title: "Remove the unused feature flag", status: "completed" },
    { id: "q2", title: "Delete the legacy onboarding screen", status: "completed" },
  ],
};

export function AgentQueue({ data = sample }: { data?: QueueData }) {
  return <AIQueue data={data} />;
}
```

## Composing with slot components

Web, SwiftUI and Compose expose the parts behind the data view. Expo renders the whole element natively and has no slots.

Web builds the two sections with `getQueueSections`, `QueueSection` and `QueueItem`. `QueueSection` takes a Lucide icon component.

```tsx check
import type { QueueData } from "@beyond-digital/aiux-protocol-types/elements";
import { Queue, QueueItem, QueueSection, getQueueSections } from "@beyond-digital/aiux-web/elements";
import { ListChecksIcon, ListTodoIcon } from "lucide-react";

export function TodoAndDone({ items }: { items: QueueData["items"] }) {
  const { todo, completed } = getQueueSections(items);

  return (
    <Queue>
      <QueueSection title={`${todo.length} to do`} icon={ListTodoIcon} defaultOpen>
        {todo.map((item) => (
          <QueueItem
            key={item.id}
            title={item.title}
            status={item.status}
            description={item.description}
            streaming
          />
        ))}
      </QueueSection>
      <QueueSection title={`${completed.length} completed`} icon={ListChecksIcon}>
        {completed.map((item) => (
          <QueueItem key={item.id} title={item.title} status={item.status} />
        ))}
      </QueueSection>
    </Queue>
  );
}
```

SwiftUI uses `AIEQueue`, `AIEQueueSection` and `AIEQueueItem`:

```swift check
import SwiftUI
import AIUXElements

struct TodoAndDone: View {
    let items: [AIEQueueItemData]

    var body: some View {
        let todo = items.filter { $0.status != .completed }
        let done = items.filter { $0.status == .completed }

        AIEQueue {
            AIEQueueSection(title: "\(todo.count) to do", icon: .listTodo, defaultOpen: true) {
                ForEach(todo) { item in
                    AIEQueueItem(
                        title: item.title,
                        status: item.status,
                        description: item.description,
                        streaming: true
                    )
                }
            }
            AIEQueueSection(title: "\(done.count) completed", icon: .listChecks) {
                ForEach(done) { item in
                    AIEQueueItem(title: item.title, status: item.status, description: item.description)
                }
            }
        }
    }
}
```

Compose uses `AIEQueue`, `AIEQueueSection` and `AIEQueueItem`. `aieQueueItemPresentation` gives the icon and trace status that the data view would use for each item.

```kotlin check
import aiux.elements.elements.AIEQueue
import aiux.elements.elements.AIEQueueItem
import aiux.elements.elements.AIEQueueSection
import aiux.elements.elements.aieQueueItemPresentation
import aiux.elements.icons.AIEIconName
import aiux.elements.model.AIEQueueItemData
import androidx.compose.runtime.Composable

@Composable
fun TodoAndDone(todo: List<AIEQueueItemData>, done: List<AIEQueueItemData>) {
    AIEQueue {
        AIEQueueSection(title = "${todo.size} to do", icon = AIEIconName.ListTodo, automaticOpen = true) {
            todo.forEach { item ->
                val presentation = aieQueueItemPresentation(item.status, streaming = true)
                AIEQueueItem(
                    title = item.title,
                    icon = presentation.icon,
                    status = presentation.status,
                    description = item.description,
                )
            }
        }
        AIEQueueSection(title = "${done.size} completed", icon = AIEIconName.ListChecks) {
            done.forEach { item ->
                val presentation = aieQueueItemPresentation(item.status, streaming = false)
                AIEQueueItem(
                    title = item.title,
                    icon = presentation.icon,
                    status = presentation.status,
                    description = item.description,
                )
            }
        }
    }
}
```

## Streaming updates

Set `streaming: true` while the run is active. Items with `in_progress` then show a running state, with a shimmering title. When the run ends, set `streaming: false`. Those items keep their in-progress icon but stop shimmering.

The element keeps no list between updates. To add, finish or reorder an item, send the whole `items` array again.

```tsx check
import type { QueueData } from "@beyond-digital/aiux-protocol-types/elements";
import { QueueView } from "@beyond-digital/aiux-web/elements";

export function LiveQueue({ items, running }: { items: QueueData["items"]; running: boolean }) {
  return <QueueView data={{ items, streaming: running }} />;
}
```

Each item needs a stable `id`. SwiftUI uses it for identity, and Compose uses it as the row key, so a changed `id` makes the row close and reopen.

## Open and closed defaults

- The to-do section is open by default. The completed section is closed.
- A section with no items is not drawn.
- An item with a `description` is collapsible and starts closed.
- Once the reader opens or closes a section, that choice stays while the section remains on screen.
- Opening takes 200 ms and closing takes 160 ms, both ease-out. The chevron rotates at the same time. Content that is open on first render appears without animation.
- With reduced motion turned on in the system settings, changes are instant. Apps can change the timing through the motion settings for their platform.

## States

| State | Data | What the reader sees |
| --- | --- | --- |
| Pending | `status: "pending"` | Empty circle, plain title. In the to-do section. |
| In progress, streaming | `status: "in_progress"`, `streaming: true` | Circle with a dot, and a shimmering title. In the to-do section. |
| In progress, not streaming | `status: "in_progress"`, `streaming: false` | Circle with a dot, plain title. |
| Completed | `status: "completed"` | Check circle, plain title. In the completed section. |
| Item with description | `description` set | A chevron. The description shows when the item is opened. |
| No items | `items: []` | Nothing is drawn. |
| Only completed items | every item `completed` | The to-do section is not drawn. The completed section is closed. |

## Events

| Action | Payload | What the host should do |
| --- | --- | --- |
| None | | The queue emits no events. Items change only when the host sends new data. |

## Behaviour and accessibility

- Status is shown by icon and by text, never by colour alone. The shimmer is decoration: it stops under reduced motion.
- A title shows on one line and truncates. A description is never truncated, so keep descriptions short enough to read.
- Empty sections are removed from the layout, so the section headings always reflect current counts.
- Touch targets are at least 44 pt on Apple platforms and 48 dp on Android.

Reference: [Queue API](../reference/queue.md).
