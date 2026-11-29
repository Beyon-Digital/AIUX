# Tool

Shows one tool call: its name, its input and output, and an approval prompt when the call needs the reader's permission to run.

## When to use

Use `tool` for a single call a model or agent made to a tool, from the moment its input streams to its output or error.

| Need | Use |
| --- | --- |
| One tool call, with optional approval | `tool` |
| An approval for something that is not a tool call, such as a deployment | [`confirmation`](confirmation.md) |
| A group of tool calls run by a sub-agent | `subagent` (see the [API reference](../reference/subagent.md)) |
| Research steps shown as a trail | [`chain-of-thought`](chain-of-thought.md) |

## Quick start

The example below shows the most important case: an approval request. The reader sees the tool name and the input before they decide. The data view reports the decision through `aiux.approval.resolve`.

### Web

```tsx check
import type { ElementEvent, ToolData } from "@beyond-digital/aiux-protocol-types/elements";
import { ToolView } from "@beyond-digital/aiux-web/elements";

declare function resolveApproval(approvalId: string, decision: "approved" | "rejected"): void;

const tool: ToolData = {
  id: "call_8f2a",
  name: "delete_file",
  state: "approval-requested",
  input: { path: "dist/old.js" },
  approval: {
    id: "ap-201",
    title: "Delete dist/old.js?",
    description: "This cannot be undone.",
  },
};

export function PendingDelete() {
  function onEvent(event: ElementEvent) {
    if (event.action !== "aiux.approval.resolve") return;
    const decision = event.payload.decision === "approved" ? "approved" : "rejected";
    resolveApproval(String(event.payload.approvalId), decision);
  }

  return <ToolView data={tool} onEvent={onEvent} />;
}
```

### SwiftUI

```swift check
import SwiftUI
import AIUXElements

struct PendingDelete: View {
    let resolve: (String, AIEToolDecision) -> Void

    private let tool = AIEToolData(
        id: "call_8f2a",
        name: "delete_file",
        state: .approvalRequested,
        input: .object(["path": .string("dist/old.js")]),
        approval: AIEToolApprovalData(
            id: "ap-201",
            title: "Delete dist/old.js?",
            description: "This cannot be undone."
        )
    )

    var body: some View {
        AIEToolView(data: tool) { event in
            guard event.action == "aiux.approval.resolve",
                  case .string(let approvalID)? = event.payload["approvalId"],
                  case .string(let raw)? = event.payload["decision"],
                  let decision = AIEToolDecision(rawValue: raw)
            else { return }
            resolve(approvalID, decision)
        }
    }
}
```

### Compose

```kotlin check
import aiux.elements.elements.AIEToolView
import aiux.elements.model.AIEToolApprovalData
import aiux.elements.model.AIEToolData
import aiux.elements.model.AIEToolState
import androidx.compose.runtime.Composable
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlinx.serialization.json.put

@Composable
fun PendingDelete(resolve: (approvalId: String, decision: String) -> Unit) {
    val tool = AIEToolData(
        id = "call_8f2a",
        name = "delete_file",
        state = AIEToolState.APPROVAL_REQUESTED,
        input = buildJsonObject { put("path", "dist/old.js") },
        approval = AIEToolApprovalData(
            id = "ap-201",
            title = "Delete dist/old.js?",
            description = "This cannot be undone.",
        ),
    )

    AIEToolView(
        data = tool,
        onEvent = { event ->
            if (event.action == "aiux.approval.resolve") {
                val approvalId = event.payload["approvalId"]?.jsonPrimitive?.content
                val decision = event.payload["decision"]?.jsonPrimitive?.content
                if (approvalId != null && decision != null) resolve(approvalId, decision)
            }
        },
    )
}
```

### Expo

```tsx check
import { AITool } from "@beyond-digital/aiux-expo/elements";
import type { ElementEvent, ToolData } from "@beyond-digital/aiux-expo/elements";

declare function resolveApproval(approvalId: string, decision: string): void;

const tool: ToolData = {
  id: "call_8f2a",
  name: "delete_file",
  state: "approval-requested",
  input: { path: "dist/old.js" },
  approval: { id: "ap-201", title: "Delete dist/old.js?", description: "This cannot be undone." },
};

export function PendingDelete() {
  return (
    <AITool
      data={tool}
      onEvent={(event: ElementEvent) => {
        if (event.action === "aiux.approval.resolve") {
          resolveApproval(String(event.payload.approvalId), String(event.payload.decision));
        }
      }}
    />
  );
}
```

Once the call runs, send the states that follow: `approval-responded`, then `output-available` with `output`, or `output-error` with `errorText`. The element does not change its own state after a decision.

## Composing with slot components

On web, the parts are `Tool`, `ToolHeader`, `ToolContent`, `ToolInput`, `ToolOutput` and `ToolApproval`. A plain line with no trigger is what you get with `collapsible={false}`.

```tsx check
import {
  Tool,
  ToolApproval,
  ToolContent,
  ToolHeader,
  ToolInput,
  ToolOutput,
} from "@beyond-digital/aiux-web/elements";

declare function resolveApproval(approvalId: string, decision: "approved" | "rejected"): void;

export function ShellRun() {
  return (
    <>
      <Tool autoOpen>
        <ToolHeader title="Ran npm ci" />
        <ToolContent>
          <ToolInput input={{ command: "npm ci" }} />
          <ToolOutput output="added 1 package in 4s" />
        </ToolContent>
      </Tool>

      <ToolApproval
        approvalId="ap-202"
        title="Run npm ci?"
        description="Installs the locked dependencies."
        toolName="run_shell"
        input={{ command: "npm ci" }}
        onEvent={(event) => {
          if (event.action === "aiux.approval.resolve") {
            resolveApproval(String(event.payload.approvalId), event.payload.decision === "approved" ? "approved" : "rejected");
          }
        }}
      />
    </>
  );
}
```

SwiftUI has `AIETool` with `AIEToolInput` and `AIEToolOutput` for the trace, and `AIEToolApproval` for the prompt. `AIEToolApproval` does not take a tool name, so put the name in the title or description yourself:

```swift check
import SwiftUI
import AIUXElements

struct ShellRun: View {
    let onDecision: (AIEToolDecision) -> Void

    var body: some View {
        VStack(alignment: .leading) {
            AIETool(title: "Ran npm ci", collapsible: true) {
                AIEToolInput(input: .object(["command": .string("npm ci")]))
                AIEToolOutput(output: .string("added 1 package in 4s"))
            }

            AIEToolApproval(
                title: "Run npm ci?",
                description: "Tool: run_shell\nInstalls the locked dependencies.",
                input: .object(["command": .string("npm ci")]),
                isResolved: false,
                onDecision: onDecision
            )
        }
    }
}
```

On Compose, `AIETool` takes a title and content, `AIEToolContent` writes the input, output and error blocks, and `AIEToolApproval` takes the tool name:

```kotlin check
import aiux.elements.elements.AIEToolApproval
import aiux.elements.elements.AIEToolContent
import aiux.elements.elements.AIETool
import androidx.compose.runtime.Composable
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlinx.serialization.json.put

@Composable
fun ShellRun(resolve: (approvalId: String, decision: String) -> Unit) {
    AIETool(title = "Ran npm ci", collapsible = true) {
        AIEToolContent(
            input = buildJsonObject { put("command", "npm ci") },
            output = JsonPrimitive("added 1 package in 4s"),
        )
    }

    AIEToolApproval(
        approvalId = "ap-202",
        title = "Run npm ci?",
        description = "Installs the locked dependencies.",
        toolName = "run_shell",
        input = buildJsonObject { put("command", "npm ci") },
        onEvent = { event ->
            if (event.action == "aiux.approval.resolve") {
                val approvalId = event.payload["approvalId"]?.jsonPrimitive?.content
                val decision = event.payload["decision"]?.jsonPrimitive?.content
                if (approvalId != null && decision != null) resolve(approvalId, decision)
            }
        },
    )
}
```

Expo does not expose slot components; use `AITool` with the data above.

## Approval handling

The approval prompt is built so the reader can see what they approve. For a tool call the prompt shows, in order:

1. The title, from `approval.title`, or "Run <name>?" when none is set.
2. A "Tool: <name>" line, on web and Compose and in `AIEToolView`.
3. The approval `description`.
4. The `input` in a code block (wrapped, up to 256 px high), above the Deny and Approve buttons.

Hosts must keep these safe:

- **Show the real input.** Send the arguments the tool will receive, not a summary. Do not put secrets in `input`; it is displayed as text.
- **Use a clear title.** Name the action and the target, such as "Delete dist/old.js?", not "Continue?".
- **Treat the event as a request.** On `aiux.approval.resolve`, check that `approvalId` matches a pending approval you issued, that it has not already been answered or expired, and that `decision` is `approved` or `rejected`. Ignore anything else.
- **Run the tool only after the decision is recorded.** Do not start the call from the client's press alone.
- **Make approvals single use.** The element disables both buttons after one press, but a second request from another window or a retry must be rejected by the host.
- **Expire approvals that wait too long.** Show them as expired with `resolvedLabel: "Expired"` on a [`confirmation`](confirmation.md).
- **Update the state.** Send `approval-responded` while the call runs, then `output-available`, `output-error` or `output-denied`.

## Open state and animation

The collapsed trace appears only once there is output or an error. Until then, the call is a plain line. Once it has a result, it is closed by default. Set `defaultOpen: true` on the data to open it, or `autoOpen` on the composable forms. Approval prompts are never collapsed.

When the reader opens or closes the call, that choice holds for the life of the view. Give the view a new identity for each call (web keys `ToolView` by `data.id`; use `.id(data.id)` in SwiftUI or `key(data.id)` in Compose) so one call's state does not carry to the next.

The open and close animation is the collapsible motion described in [Reasoning](reasoning.md#open-state-and-animation): 200 ms to open, 160 ms to close, ease-out, and instant under reduced motion.

## States

| State | Data | What the reader sees |
| --- | --- | --- |
| Input streaming or available | `input-streaming` or `input-available` | "Running <name>" with the title shimmering. A plain line. If `streaming` is `false`, shows "Failed to run <name>" instead. |
| Approval requested | `approval-requested` | Approval prompt with the tool name, description and input. Deny and Approve buttons. |
| Approval responded | `approval-responded` | "Running <name>". |
| Output available | `output-available` | "Ran <name>". Collapsible, with the input and the output in code blocks. |
| Output error | `output-error` | "Failed to run <name>" in the error colour. The `errorText` shows in a destructive block. |
| Output denied | `output-denied` | "Denied <name>". |
| Custom title | `title: "Searched 3 files"` | Replaces "Ran" or "Running" in every state except the approval prompt, which uses `approval.title`. |

Input and output stay inside the collapsed call until the reader opens it. The approval prompt is the exception: the reader must see the input before deciding.

## Events

| Action | Payload | What the host should do |
| --- | --- | --- |
| `aiux.approval.resolve` | `approvalId`, `decision` (`"approved"` or `"rejected"`), `messageId?`, `partId?` | Look up the pending approval by `approvalId`. Reject unknown or answered IDs. On `approved`, run the tool; on `rejected`, mark the call denied. Send the next state. |

On SwiftUI, `AIEToolView` emits the event once per approval. The enum `AIEToolDecision` has the raw values `approved` and `rejected`.

## Behaviour and accessibility

- The approval buttons are labelled Deny and Approve, and both disable after one press.
- The call's status is spoken with its title: "Running", "Ran", "Failed", or "Denied".
- Error text sits in a destructive block and is not signalled by colour alone.
- Code blocks wrap their text and scroll sideways when they do not wrap.
- Touch targets for the trigger and the buttons are at least 44 pt on Apple platforms and 48 dp on Android.

Reference: [Tool API](../reference/tool.md).
