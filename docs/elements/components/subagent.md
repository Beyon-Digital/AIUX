# Subagent

Shows one run of a subagent as a collapsible row: its task, the model and tools it used, the calls it made, and its output.

## When to use

Use `subagent` when the host delegates work to a named agent and wants the reader to see what that agent was asked, which model and tools it used, and what it returned.

| Need | Use |
| --- | --- |
| One run of a named subagent, with its calls and output | `subagent` |
| One tool call and its input and output | `tool` |
| The steps of the main agent's own research | `chain-of-thought` |
| A checklist of work items | `queue` |

Calls inside a subagent run are shown as a nested list of simple rows. For a single call that needs an approval, use `tool` instead.

## Quick start

The subagent emits no events. The view shows the run as the host last sent it.

### Web

```tsx check
import type { SubagentData } from "@beyond-digital/aiux-protocol-types/elements";
import { SubagentView } from "@beyond-digital/aiux-web/elements";

const review: SubagentData = {
  name: "reviewer",
  status: "complete",
  model: "Deep",
  durationMs: 65000,
  task: "Review the diff in the checkout module for error handling gaps.",
  tools: ["read_file", "run_tests"],
  calls: [
    { id: "c1", title: "Read checkout/cart.ts", status: "complete" },
    { id: "c2", title: "Run the checkout test suite", status: "complete" },
  ],
  output: "No blocking issues found.\n\nTwo nits:\n- The catch block in `submitOrder` swallows the network error.",
};

export function ReviewerRun({ data = review }: { data?: SubagentData }) {
  return <SubagentView data={data} />;
}
```

### SwiftUI

```swift check
import SwiftUI
import AIUXElements

struct ResearcherRun: View {
    static let sample = AIESubagentData(
        name: "researcher",
        status: .running,
        model: "Fast",
        durationMs: nil,
        task: "Find every call site of parseConfig and note which ones pass a partial config.",
        tools: ["grep", "read_file"],
        calls: [
            AIESubagentCallData(id: "c1", title: "Search for parseConfig", status: .complete),
            AIESubagentCallData(id: "c2", title: "Read config/loader.ts", status: .running),
        ],
        output: nil,
        defaultOpen: nil
    )

    let data: AIESubagentData

    var body: some View {
        AIESubagentView(data: data)
    }
}
```

### Compose

```kotlin check
import aiux.elements.elements.AIESubagentView
import aiux.elements.model.AIESubagentCallData
import aiux.elements.model.AIESubagentData
import aiux.elements.model.AIEStepStatus
import androidx.compose.runtime.Composable

private val sampleRun = AIESubagentData(
    name = "researcher",
    status = AIEStepStatus.RUNNING,
    model = "Fast",
    task = "Find every call site of parseConfig and note which ones pass a partial config.",
    tools = listOf("grep", "read_file"),
    calls = listOf(
        AIESubagentCallData(id = "c1", title = "Search for parseConfig", status = AIEStepStatus.COMPLETE),
        AIESubagentCallData(id = "c2", title = "Read config/loader.ts", status = AIEStepStatus.RUNNING),
    ),
)

@Composable
fun ResearcherRun(data: AIESubagentData = sampleRun) {
    AIESubagentView(data = data)
}
```

### Expo

```tsx check
import { AISubagent } from "@beyond-digital/aiux-expo/elements";
import type { SubagentData } from "@beyond-digital/aiux-expo/elements";

const failed: SubagentData = {
  name: "migrator",
  status: "error",
  model: "Deep",
  durationMs: 4800,
  task: "Apply the pending migrations to the staging database.",
  tools: ["run_shell"],
  calls: [{ id: "c1", title: "Run db migrate on staging", status: "error" }],
  output: "Error: lock timeout on table orders after 3000 ms",
};

export function MigrationRun() {
  return <AISubagent data={failed} style={{ marginVertical: 8 }} />;
}
```

## Composing with slot components

Web, SwiftUI and Compose expose the parts. Each part is optional; the data view builds them in this order: header, task, tools, calls, output.

Web:

```tsx check
import {
  Subagent,
  SubagentCalls,
  SubagentContent,
  SubagentHeader,
  SubagentOutput,
  SubagentTask,
  SubagentTools,
} from "@beyond-digital/aiux-web/elements";

export function ReviewerRun() {
  return (
    <Subagent autoOpen>
      <SubagentHeader title="Ran the reviewer agent" model="Deep" description="1m 5s" />
      <SubagentContent>
        <SubagentTask>Review the diff in the checkout module for error handling gaps.</SubagentTask>
        <SubagentTools tools={["read_file", "run_tests"]} />
        <SubagentCalls calls={[{ id: "c1", title: "Read checkout/cart.ts", status: "complete" }]} />
        <SubagentOutput output="No blocking issues found." />
      </SubagentContent>
    </Subagent>
  );
}
```

SwiftUI:

```swift check
import SwiftUI
import AIUXElements

struct ReviewerRun: View {
    var body: some View {
        AIESubagent(title: "Running the reviewer agent", status: .running, model: "Deep", description: "48s") {
            AIESubagentCall(title: "Read checkout/cart.ts", status: .complete)
            AIESubagentCall(title: "Run the checkout test suite", status: .running)
            AIESubagentOutput(output: "No blocking issues found.")
        }
    }
}
```

Compose:

```kotlin check
import aiux.elements.elements.AIESubagent
import aiux.elements.elements.AIESubagentCalls
import aiux.elements.elements.AIESubagentOutput
import aiux.elements.elements.AIESubagentTools
import aiux.elements.model.AIEStepStatus
import aiux.elements.model.AIESubagentCallData
import aiux.elements.primitives.AIETraceStatus
import androidx.compose.runtime.Composable

@Composable
fun ReviewerRun() {
    AIESubagent(
        title = "Running the reviewer agent",
        status = AIETraceStatus.Running,
        model = "Deep",
        description = "48s",
    ) {
        AIESubagentTools(tools = listOf("read_file", "run_tests"))
        AIESubagentCalls(
            calls = listOf(
                AIESubagentCallData(id = "c1", title = "Read checkout/cart.ts", status = AIEStepStatus.COMPLETE),
            ),
        )
        AIESubagentOutput(output = "No blocking issues found.")
    }
}
```

Expo renders the whole run natively and has no slots.

## Streaming updates

A run does not stream text. The host sends a new `data` object when a call starts or finishes, or when the run ends and the `output` and `durationMs` are known. Call statuses move from `running` to `complete` or `error` as the host reports them.

## Open and closed defaults

- A subagent run is closed until the reader opens it.
- Setting `defaultOpen: true` in the data opens it on first render. The composed forms take a flag for the same purpose: `autoOpen` on web's `Subagent`, and `automaticOpen` on SwiftUI's and Compose's `AIESubagent`.
- Once the reader toggles the run, their choice wins.
- Opening takes 200 ms and closing takes 160 ms, both ease-out, with the height and content opacity animating together. Reduced motion makes changes instant.

## States

| State | Data | What the reader sees |
| --- | --- | --- |
| Pending | `status: "pending"` | "Running the X agent" at reduced opacity, with no duration until one is given. |
| Running | `status: "running"` | "Running the X agent" with a shimmering title. |
| Complete | `status: "complete"` | "Ran the X agent", with the duration (for example "48s" or "1m 5s") when `durationMs` is set. |
| Failed | `status: "error"` | "Failed to run the X agent" in the error colour, with the same duration. |
| Calls in progress | a call with `running` | That call shows its spinner and shimmering title. |
| No output | `output` absent or empty | No output block. |

## Events

| Action | Payload | What the host should do |
| --- | --- | --- |
| None | | The subagent emits no events. Use the host's own controls to cancel or retry a run. |

## Behaviour and accessibility

- The status is read with the title, so the state does not depend on colour. A failed run also uses the error icon.
- The task and the tool names are plain text. Tools appear as badges.
- Output is shown as a read-only code block with a copy action. It is not interpreted as markdown.
- The trigger reads as a button with its expanded state. Calls are listed in a nested trace, and each call announces its own status.
- Touch targets are at least 44 pt on Apple platforms and 48 dp on Android.

Reference: [Subagent API](../reference/subagent.md).
