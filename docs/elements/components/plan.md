# Plan

Shows an ordered set of steps for a piece of work, with a count of finished steps and a live marker while the plan is being written.

## When to use

Use `plan` when an agent lays out the steps it will take for a task and you want the reader to follow progress through them.

| Need | Use |
| --- | --- |
| Ordered steps for the whole piece of work, with a "N of M done" count | `plan` |
| A checklist of work items, each possibly touching files | [`task`](task.md) |
| The research steps an agent took so far | [`chain-of-thought`](chain-of-thought.md) |
| A single step's detail when the step is a tool call | [`tool`](tool.md) |
| The model's reasoning text | [`reasoning`](reasoning.md) |

Plan and task look alike. Use plan for the path forward; use task for work in progress, with the files it touches.

## Quick start

A plan takes its title, its steps and a `streaming` flag. It emits no events, so the examples have no `onEvent` handler. Send the whole plan again whenever a step changes.

### Web

```tsx check
import type { PlanData } from "@beyond-digital/aiux-protocol-types/elements";
import { PlanView } from "@beyond-digital/aiux-web/elements";

const migration: PlanData = {
  title: "Migrate the billing webhooks",
  description: "Move from polling to signed webhook delivery",
  streaming: true,
  steps: [
    { id: "p1", title: "Add the signing secret to the config", status: "complete" },
    {
      id: "p2",
      title: "Write the webhook receiver with signature checks",
      status: "running",
      detail: "Verifying the HMAC header against the raw body.",
    },
    { id: "p3", title: "Remove the polling job", status: "pending" },
  ],
};

export function MigrationPlan() {
  return <PlanView data={migration} />;
}
```

### SwiftUI

```swift check
import SwiftUI
import AIUXElements

struct MigrationPlan: View {
    private let migration = AIEPlanData(
        title: "Migrate the billing webhooks",
        description: "Move from polling to signed webhook delivery",
        streaming: true,
        steps: [
            AIEPlanStepData(id: "p1", title: "Add the signing secret to the config", status: .complete),
            AIEPlanStepData(
                id: "p2",
                title: "Write the webhook receiver with signature checks",
                status: .running,
                detail: "Verifying the HMAC header against the raw body."
            ),
            AIEPlanStepData(id: "p3", title: "Remove the polling job", status: .pending),
        ]
    )

    var body: some View {
        AIEPlanView(data: migration)
    }
}
```

### Compose

```kotlin check
import aiux.elements.elements.AIEPlanView
import aiux.elements.model.AIEPlanData
import aiux.elements.model.AIEPlanStepData
import aiux.elements.model.AIEStepStatus
import androidx.compose.runtime.Composable

@Composable
fun MigrationPlan() {
    val migration = AIEPlanData(
        title = "Migrate the billing webhooks",
        description = "Move from polling to signed webhook delivery",
        streaming = true,
        steps = listOf(
            AIEPlanStepData(id = "p1", title = "Add the signing secret to the config", status = AIEStepStatus.COMPLETE),
            AIEPlanStepData(
                id = "p2",
                title = "Write the webhook receiver with signature checks",
                status = AIEStepStatus.RUNNING,
                detail = "Verifying the HMAC header against the raw body.",
            ),
            AIEPlanStepData(id = "p3", title = "Remove the polling job", status = AIEStepStatus.PENDING),
        ),
    )

    AIEPlanView(data = migration)
}
```

### Expo

```tsx check
import { AIPlan } from "@beyond-digital/aiux-expo/elements";
import type { PlanData } from "@beyond-digital/aiux-expo/elements";

const migration: PlanData = {
  title: "Apply the orders schema change",
  streaming: false,
  steps: [
    { id: "p1", title: "Back up the orders table", status: "complete" },
    {
      id: "p2",
      title: "Run the migration on staging",
      status: "error",
      detail: "The staging database rejected the change: column already exists.",
    },
    { id: "p3", title: "Deploy to production", status: "pending" },
  ],
};

export function MigrationPlan() {
  return <AIPlan data={migration} />;
}
```

Expo compares `data` by reference, so pass a new object when a step changes.

## Composing with slot components

On web, `Plan` takes a header, an optional description, and step rows. On Compose, `AIEPlan` takes a title, a status, a description, and steps placed in its content.

```tsx check
import { Plan, PlanContent, PlanDescription, PlanHeader, PlanStep } from "@beyond-digital/aiux-web/elements";

export function SchemaSteps() {
  return (
    <Plan>
      <PlanHeader title="Plan: Apply the orders schema change" description="1 of 3 done" status="running" />
      <PlanContent>
        <PlanDescription>Three steps, with a backup first.</PlanDescription>
        <PlanStep title="Back up the orders table" status="complete" />
        <PlanStep
          title="Run the migration on staging"
          status="error"
          detail="The staging database rejected the change: column already exists."
        />
        <PlanStep title="Deploy to production" status="pending" />
      </PlanContent>
    </Plan>
  );
}
```

```kotlin check
import aiux.elements.elements.AIEPlan
import aiux.elements.elements.AIEPlanStep
import aiux.elements.model.AIEStepStatus
import aiux.elements.primitives.AIETraceStatus
import androidx.compose.runtime.Composable

@Composable
fun SchemaSteps() {
    AIEPlan(
        title = "Plan: Apply the orders schema change",
        status = AIETraceStatus.Running,
        description = "1 of 3 done",
    ) {
        AIEPlanStep(title = "Back up the orders table", status = AIEStepStatus.COMPLETE)
        AIEPlanStep(
            title = "Run the migration on staging",
            status = AIEStepStatus.ERROR,
            detail = "The staging database rejected the change: column already exists.",
        )
        AIEPlanStep(title = "Deploy to production", status = AIEStepStatus.PENDING)
    }
}
```

```swift check
import SwiftUI
import AIUXElements

struct SchemaSteps: View {
    var body: some View {
        AIEPlan(
            title: "Plan: Apply the orders schema change",
            status: .running,
            description: "1 of 3 done"
        ) {
            AIEPlanStep(title: "Back up the orders table", status: .complete)
            AIEPlanStep(
                title: "Run the migration on staging",
                status: .error,
                detail: "The staging database rejected the change: column already exists."
            )
            AIEPlanStep(title: "Deploy to production", status: .pending)
        }
    }
}
```

Expo does not expose slot components; use `AIPlan` with the data.

## Open state and animation

A plan is open by default, so the reader sees the steps without opening anything. Set `defaultOpen: false` on the data to start closed. On web, the composable `Plan` takes `autoOpen`; on Compose, `AIEPlan` takes `automaticOpen`; on SwiftUI, `AIEPlan` takes `automaticOpen`. All three default to open.

The reader's toggle wins. Once the reader closes or opens the plan, later updates to steps or `streaming` do not change its open state. The plan does not close itself when the last step completes. To start a new plan with the default state, give the view a new identity (a new `key` on web, `.id(...)` on SwiftUI, or a new `key(...)` block in Compose).

The plan opens and closes with the collapsible motion: 200 ms to open and 160 ms to close, both ease-out, with the chevron rotating in the same time. Steps added while the plan is open appear at once. See [Reasoning](reasoning.md#open-state-and-animation) for the settings that change this.

## States

| State | Data | What the reader sees |
| --- | --- | --- |
| Streaming | `streaming: true` | "Plan: <title>" with a shimmering title. Header description "N of M done". The route icon is running. |
| Settled | `streaming: false` or not set | Same title and count, without the shimmer. |
| Step complete | `status: "complete"` | Check icon. The count goes up by one. |
| Step running | `status: "running"` | Dot icon with a shimmering title. |
| Step pending | `status: "pending"` | Plain circle, dimmed. |
| Step error | `status: "error"` | Cross icon in the error colour, the word "failed" is spoken, and the detail shows beneath. |
| Description | `description: "..."` | Muted text above the steps. The header count is computed, not taken from the description. |

## Events

This element emits no events. Steps are display only. To react to a step, the host reads its own agent state and sends a new plan.

## Behaviour and accessibility

- The header is a button with its expanded state. The title and count are spoken.
- Step states use an icon and a word, so colour is not the only cue.
- The shimmer stops under reduced motion, and the step icons keep their shape.
- Steps keep their order. The host decides the order; the element does not sort them.

Reference: [Plan API](../reference/plan.md).
