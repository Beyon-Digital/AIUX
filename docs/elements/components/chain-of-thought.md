# Chain of thought

Shows the research steps an agent took, each with its status, detail and results, inside one collapsible trace.

## When to use

Use `chain-of-thought` when an agent looked things up on the way to an answer and you want to show the trail: what it searched, what it read and what it found.

| Need | Use |
| --- | --- |
| The research steps with results per step | `chain-of-thought` |
| The model's reasoning text | [`reasoning`](reasoning.md) |
| Steps the agent intends to take, with a progress count | [`plan`](plan.md) |
| A checklist of work items with files | [`task`](task.md) |
| One tool call and its output | [`tool`](tool.md) |

## Quick start

The element takes its steps as data and emits no events. Steps update as they run: a step moves from `pending` to `running` to `complete` or `error`, and the chain sets `running` until the last step finishes.

### Web

```tsx check
import type { ChainOfThoughtData } from "@beyond-digital/aiux-protocol-types/elements";
import { ChainOfThoughtView } from "@beyond-digital/aiux-web/elements";

const research: ChainOfThoughtData = {
  running: true,
  steps: [
    {
      id: "s1",
      title: "Search the repository for the rate limiter",
      status: "complete",
      detail: "Matched 4 files under src/middleware.",
      results: ["src/middleware/rateLimit.ts", "src/config/limits.ts"],
    },
    {
      id: "s2",
      title: "Read the Redis client setup",
      status: "running",
      detail: "Checking how connections are pooled between workers.",
    },
    {
      id: "s3",
      title: "Compare the sliding window and fixed window options",
      status: "pending",
    },
  ],
};

export function ReplyResearch() {
  return <ChainOfThoughtView data={research} />;
}
```

### SwiftUI

```swift check
import SwiftUI
import AIUXElements

struct ReplyResearch: View {
    private let research = AIEChainOfThoughtData(
        steps: [
            AIEChainOfThoughtStepData(
                id: "s1",
                title: "Read the failing CI log",
                status: .complete,
                detail: "The job failed on the lint step, not the tests.",
                results: ["eslint-plugin-import", "eslint-config-next"]
            ),
            AIEChainOfThoughtStepData(
                id: "s2",
                title: "Confirm the fix locally",
                status: .running,
                detail: "Linting all 212 files."
            ),
        ],
        running: true
    )

    var body: some View {
        AIEChainOfThoughtView(data: research)
    }
}
```

### Compose

```kotlin check
import aiux.elements.elements.AIEChainOfThoughtView
import aiux.elements.model.AIEChainOfThoughtData
import aiux.elements.model.AIEChainOfThoughtStepData
import aiux.elements.model.AIEStepStatus
import androidx.compose.runtime.Composable

@Composable
fun ReplyResearch() {
    val research = AIEChainOfThoughtData(
        steps = listOf(
            AIEChainOfThoughtStepData(
                id = "s1",
                title = "Read the failing CI log",
                status = AIEStepStatus.COMPLETE,
                detail = "The job failed on the lint step, not the tests.",
                results = listOf("eslint-plugin-import", "eslint-config-next"),
            ),
            AIEChainOfThoughtStepData(
                id = "s2",
                title = "Confirm the fix locally",
                status = AIEStepStatus.RUNNING,
                detail = "Linting all 212 files.",
            ),
        ),
        running = true,
    )

    AIEChainOfThoughtView(data = research)
}
```

### Expo

```tsx check
import { AIChainOfThought } from "@beyond-digital/aiux-expo/elements";
import type { ChainOfThoughtData } from "@beyond-digital/aiux-expo/elements";

const research: ChainOfThoughtData = {
  running: false,
  steps: [
    { id: "s1", title: "Read the failing CI log", status: "complete", detail: "The job failed on the lint step." },
    { id: "s2", title: "Check the ESLint rule that changed", status: "complete", results: ["eslint-plugin-import"] },
  ],
};

export function ReplyResearch() {
  return <AIChainOfThought data={research} />;
}
```

Expo compares `data` by reference, so build a new object each time the steps change.

## Composing with slot components

On web, build the trace yourself from the trigger, content and step parts. This example opens while running and sets the step results as badges.

```tsx check
import {
  ChainOfThought,
  ChainOfThoughtContent,
  ChainOfThoughtStep,
  ChainOfThoughtTrigger,
} from "@beyond-digital/aiux-web/elements";

export function RepoSearch() {
  return (
    <ChainOfThought autoOpen>
      <ChainOfThoughtTrigger title="Searching the repository" status="running" />
      <ChainOfThoughtContent>
        <ChainOfThoughtStep
          id="s1"
          title="Matched the rate limiter"
          status="complete"
          detail="Found it in src/middleware."
          results={["src/middleware/rateLimit.ts"]}
        />
        <ChainOfThoughtStep id="s2" title="Read the Redis client setup" status="running" />
      </ChainOfThoughtContent>
    </ChainOfThought>
  );
}
```

On Compose, `AIEChainOfThought` takes a title and a content lambda, and each step is an `AIEChainOfThoughtStep` inside `AIEChainOfThoughtSteps`:

```kotlin check
import aiux.elements.elements.AIEChainOfThought
import aiux.elements.elements.AIEChainOfThoughtStep
import aiux.elements.elements.AIEChainOfThoughtSteps
import aiux.elements.model.AIEStepStatus
import aiux.elements.primitives.AIETraceStatus
import androidx.compose.runtime.Composable

@Composable
fun RepoSearch() {
    AIEChainOfThought(
        title = "Searching the repository",
        status = AIETraceStatus.Running,
        autoOpen = true,
    ) {
        AIEChainOfThoughtSteps {
            AIEChainOfThoughtStep(
                title = "Matched the rate limiter",
                status = AIEStepStatus.COMPLETE,
                detail = "Found it in src/middleware.",
                results = listOf("src/middleware/rateLimit.ts"),
            )
            AIEChainOfThoughtStep(
                title = "Read the Redis client setup",
                status = AIEStepStatus.RUNNING,
            )
        }
    }
}
```

SwiftUI has no public slot view for chain of thought; use `AIEChainOfThoughtView`. Expo does not expose slot components.

## Open state and animation

**Default open rules.** The chain is open while it is running and closed once it finishes. Set `running: true` while steps are still arriving. A `defaultOpen` value in the data replaces this rule: `defaultOpen: true` opens a finished chain, and `defaultOpen: false` keeps a running chain closed. Compose's `autoOpen` on the composable form is the host-side equivalent, and it defaults to closed.

**The reader's choice wins.** Once the reader opens or closes the chain, later updates to `running` or steps do not change it. The element has no controlled open prop. To show a new research run with the default state, give the view a new identity (a new `key` on web, `.id(...)` on SwiftUI, or a new `key(...)` block in Compose).

**Animation.** Open and close use the collapsible motion: 200 ms to open and 160 ms to close, both ease-out, with the chevron rotating in the same time. Steps that are added while the chain is open appear at once, without the height animation. The motion settings and their overrides are described in [Reasoning](reasoning.md#open-state-and-animation). The same settings apply to this element.

## States

| State | Data | What the reader sees |
| --- | --- | --- |
| Running | `running: true` | Title "Researching", shimmering. Open. |
| Finished | `running: false` | Title "Researched in N steps". Closed. One step is "Researched in 1 step". |
| Step complete | step `status: "complete"` | Check icon. Detail and result badges shown under the step. |
| Step running | step `status: "running"` | Step shimmers with a dot icon. |
| Step pending | step `status: "pending"` | Dimmed circle icon. |
| Step error | step `status: "error"` | Cross icon in the error colour, and the spoken word "failed". The chain title does not change. |
| Custom title | `title: "Checked two sources"` | Replaces the derived title in every state. |

## Events

This element emits no events. Steps, details and results are display only. To act on a result, handle the click in the host's own UI or use [`sources`](sources.md) for links.

## Behaviour and accessibility

- The trigger is a button with its expanded state. The title is spoken with the running state when it applies.
- Steps use an icon and a word for their state, so colour is not the only signal.
- `results` are shown as secondary badges. Keep them short, such as a file name or host name.
- Long detail text wraps. Unicode titles are supported.
- The shimmer is off under reduced motion. Closing content is clipped and hidden from screen readers.

Reference: [Chain of thought API](../reference/chain-of-thought.md).
