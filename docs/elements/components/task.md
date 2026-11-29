# Task

Shows a list of work items under one title, with the files each item touches, so the reader can follow work in progress.

## When to use

Use `task` for a list of work items an agent is carrying out, where each item can name the files it reads or changes.

| Need | Use |
| --- | --- |
| A checklist of work items with files | `task` |
| An ordered plan of steps with a "N of M done" count | [`plan`](plan.md) |
| The research steps an agent took, with results | [`chain-of-thought`](chain-of-thought.md) |
| One tool call with its input and output | [`tool`](tool.md) |
| Work split into to-do and completed sections | [`queue`](../reference/queue.md) |

## Quick start

A task takes a title, a task-level status and its items. It emits no events, so the examples have no `onEvent` handler. Send the whole task again whenever an item changes.

### Web

```tsx check
import type { TaskData } from "@beyond-digital/aiux-protocol-types/elements";
import { TaskView } from "@beyond-digital/aiux-web/elements";

const investigation: TaskData = {
  title: "Investigating flaky checkout tests",
  status: "running",
  items: [
    { id: "t1", title: "Find tests that use the shared clock", status: "complete", icon: "search" },
    {
      id: "t2",
      title: "Read the clock helper",
      status: "complete",
      icon: "file",
      files: ["src/checkout/clock.ts"],
    },
    {
      id: "t3",
      title: "Check the cart expiry assertions",
      status: "running",
      icon: "file",
      files: ["src/checkout/cart.test.ts", "src/checkout/expiry.ts"],
    },
  ],
};

export function CheckoutTask() {
  return <TaskView data={investigation} />;
}
```

### SwiftUI

```swift check
import SwiftUI
import AIUXElements

struct CheckoutTask: View {
    private let investigation = AIETaskData(
        title: "Investigating flaky checkout tests",
        status: .running,
        items: [
            AIETaskItemData(id: "t1", title: "Find tests that use the shared clock", status: .complete, icon: .search),
            AIETaskItemData(
                id: "t2",
                title: "Read the clock helper",
                status: .complete,
                icon: .file,
                files: ["src/checkout/clock.ts"]
            ),
            AIETaskItemData(
                id: "t3",
                title: "Check the cart expiry assertions",
                status: .running,
                icon: .file,
                files: ["src/checkout/cart.test.ts", "src/checkout/expiry.ts"]
            ),
        ]
    )

    var body: some View {
        AIETaskView(data: investigation)
    }
}
```

### Compose

```kotlin check
import aiux.elements.elements.AIETaskView
import aiux.elements.model.AIEStepStatus
import aiux.elements.model.AIETaskData
import aiux.elements.model.AIETaskItemData
import aiux.elements.model.AIETaskItemIcon
import androidx.compose.runtime.Composable

@Composable
fun CheckoutTask() {
    val investigation = AIETaskData(
        title = "Investigating flaky checkout tests",
        status = AIEStepStatus.RUNNING,
        items = listOf(
            AIETaskItemData(
                id = "t1",
                title = "Find tests that use the shared clock",
                status = AIEStepStatus.COMPLETE,
                icon = AIETaskItemIcon.SEARCH,
            ),
            AIETaskItemData(
                id = "t2",
                title = "Read the clock helper",
                status = AIEStepStatus.COMPLETE,
                icon = AIETaskItemIcon.FILE,
                files = listOf("src/checkout/clock.ts"),
            ),
            AIETaskItemData(
                id = "t3",
                title = "Check the cart expiry assertions",
                status = AIEStepStatus.RUNNING,
                icon = AIETaskItemIcon.FILE,
                files = listOf("src/checkout/cart.test.ts", "src/checkout/expiry.ts"),
            ),
        ),
    )

    AIETaskView(data = investigation)
}
```

### Expo

```tsx check
import { AITask } from "@beyond-digital/aiux-expo/elements";
import type { TaskData } from "@beyond-digital/aiux-expo/elements";

const cleanup: TaskData = {
  title: "Updated the lint config",
  status: "complete",
  items: [
    { id: "t1", title: "Enable the import order rule", status: "complete", icon: "file", files: [".eslintrc.cjs"] },
    { id: "t2", title: "Fix 14 files with the new order", status: "complete", icon: "none" },
  ],
};

export function LintTask() {
  return <AITask data={cleanup} />;
}
```

Expo compares `data` by reference, so pass a new object when an item changes.

## Composing with slot components

On web, `Task` takes a header and a content area that holds `TaskItem` rows. On Compose, `AIETask` takes a title, a trace status and items in its content. SwiftUI's `AIETask` takes the same kind of content.

```tsx check
import { Task, TaskContent, TaskHeader, TaskItem } from "@beyond-digital/aiux-web/elements";

export function LintFixes() {
  return (
    <Task autoOpen={false}>
      <TaskHeader title="Updating the lint config" status="running" />
      <TaskContent>
        <TaskItem title="Enable the import order rule" status="complete" icon="file" files={[".eslintrc.cjs"]} />
        <TaskItem title="Fix 14 files with the new order" status="running" />
      </TaskContent>
    </Task>
  );
}
```

```kotlin check
import aiux.elements.elements.AIETask
import aiux.elements.elements.AIETaskItem
import aiux.elements.icons.AIEIconName
import aiux.elements.primitives.AIETraceStatus
import androidx.compose.runtime.Composable

@Composable
fun LintFixes() {
    AIETask(
        title = "Updating the lint config",
        status = AIETraceStatus.Running,
        automaticOpen = false,
    ) {
        AIETaskItem(
            title = "Enable the import order rule",
            status = AIETraceStatus.Done,
            icon = AIEIconName.File,
            files = listOf(".eslintrc.cjs"),
        )
        AIETaskItem(title = "Fix 14 files with the new order", status = AIETraceStatus.Running)
    }
}
```

```swift check
import SwiftUI
import AIUXElements

struct LintFixes: View {
    var body: some View {
        AIETask(title: "Updating the lint config", status: .running, automaticOpen: false) {
            AIETaskItem(title: "Enable the import order rule", status: .complete, icon: .file, files: [".eslintrc.cjs"])
            AIETaskItem(title: "Fix 14 files with the new order", status: .running)
        }
    }
}
```

Expo does not expose slot components; use `AITask`.

## Open state and animation

A task is open while it is running or pending, and closed once it is complete. The data's `defaultOpen` overrides this: `defaultOpen: true` opens a finished task, and `defaultOpen: false` keeps a running task closed. The composable forms take the same default as `autoOpen` on web and `automaticOpen` on Compose and SwiftUI. Those default to closed, so pass `true` to open.

The reader's toggle wins from then on. Updates to items do not move a task the reader has opened or closed. To start a new task with the default state, give the view a new identity (a new `key` on web, `.id(...)` on SwiftUI, or a new `key(...)` block in Compose).

Open and close use the collapsible motion: 200 ms to open and 160 ms to close, both ease-out, with the chevron rotating in the same time. Items added while the task is open appear at once. The settings that change this are described in [Reasoning](reasoning.md#open-state-and-animation).

## States

| State | Data | What the reader sees |
| --- | --- | --- |
| Running | `status: "running"` | Title shimmers. Open. |
| Pending | `status: "pending"` | Title dimmed. Open. |
| Complete | `status: "complete"` | Plain title, closed. |
| Error | `status: "error"` | Title in the error colour, with the word "failed" spoken. Closed unless `defaultOpen` is set. |
| Item complete | item `status: "complete"` | Check icon. |
| Item running | item `status: "running"` | Shimmering title. |
| Item pending | item `status: "pending"` | Dimmed title. |
| Item error | item `status: "error"` | Error colour and the word "failed". |
| Item icon | `icon: "search"` or `"file"` | A magnifier or a file icon before the title. `"none"` shows no icon. |
| Item files | `files: ["src/a.ts"]` | File names as outline badges under the item. |

## Events

This element emits no events. Items and files are display only. If the reader needs to open a file, handle that in your app's own UI.

## Behaviour and accessibility

- The task header is a button with its expanded state. Its status is spoken.
- Item states use an icon and a word, so colour is not the only cue.
- File names are shown as text in badges. Long names truncate, and the full name is in the text.
- Items keep the order you send them in.
- The shimmer is off under reduced motion.

Reference: [Task API](../reference/task.md).
