# Confirmation

Asks the reader to approve or deny an action, then leaves a single trace line recording the answer.

## When to use

Use `confirmation` to gate an action the agent wants to take, when the action is not a tool call that shows its own output. Examples are a deployment, a push to a remote, or a write to a file the reader owns.

| Need | Use |
| --- | --- |
| Approve or deny a tool call, and show its output | [`tool`](tool.md) |
| Approve or deny an action with no tool output | `confirmation` |
| Show the record of an approval that was already answered | `confirmation` with `state` set to a resolved value |

If the approval gates a tool call, prefer `tool`: it shows the call, its input and its output together.

## Quick start

The data view takes the approval and emits `aiux.approval.resolve` when the reader presses Deny or Approve.

### Web

```tsx check
import type { ConfirmationData, ElementEvent } from "@beyond-digital/aiux-protocol-types/elements";
import { ConfirmationView } from "@beyond-digital/aiux-web/elements";

declare function resolveApproval(approvalId: string, decision: "approved" | "rejected"): void;

const push: ConfirmationData = {
  id: "ap-104",
  title: "Push the branch to origin?",
  description: "Pushes feat/checkout-v2. A force push would rewrite the remote history.",
  state: "approval-requested",
  toolName: "push_branch",
  input: { branch: "feat/checkout-v2", remote: "origin" },
};

export function PushApproval() {
  function onEvent(event: ElementEvent) {
    if (event.action !== "aiux.approval.resolve") return;
    const decision = event.payload.decision === "approved" ? "approved" : "rejected";
    resolveApproval(String(event.payload.approvalId), decision);
  }

  return <ConfirmationView data={push} onEvent={onEvent} />;
}
```

### SwiftUI

```swift check
import SwiftUI
import AIUXElements

struct PushApproval: View {
    let resolve: (String, String) -> Void

    private let push = AIEConfirmationData(
        id: "ap-104",
        title: "Push the branch to origin?",
        description: "Pushes feat/checkout-v2. A force push would rewrite the remote history.",
        state: .approvalRequested,
        toolName: "push_branch",
        input: .object(["branch": .string("feat/checkout-v2"), "remote": .string("origin")])
    )

    var body: some View {
        AIEConfirmationView(data: push) { event in
            guard event.action == "aiux.approval.resolve",
                  case .string(let approvalID)? = event.payload["approvalId"],
                  case .string(let decision)? = event.payload["decision"]
            else { return }
            resolve(approvalID, decision)
        }
    }
}
```

### Compose

```kotlin check
import aiux.elements.elements.AIEConfirmationView
import aiux.elements.model.AIEConfirmationData
import aiux.elements.model.AIEConfirmationState
import androidx.compose.runtime.Composable
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlinx.serialization.json.put

@Composable
fun PushApproval(resolve: (approvalId: String, decision: String) -> Unit) {
    val push = AIEConfirmationData(
        id = "ap-104",
        title = "Push the branch to origin?",
        description = "Pushes feat/checkout-v2. A force push would rewrite the remote history.",
        state = AIEConfirmationState.APPROVAL_REQUESTED,
        toolName = "push_branch",
        input = buildJsonObject {
            put("branch", "feat/checkout-v2")
            put("remote", "origin")
        },
    )

    AIEConfirmationView(
        data = push,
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
import { AIConfirmation } from "@beyond-digital/aiux-expo/elements";
import type { ConfirmationData, ElementEvent } from "@beyond-digital/aiux-expo/elements";

declare function resolveApproval(approvalId: string, decision: string): void;

const push: ConfirmationData = {
  id: "ap-104",
  title: "Push the branch to origin?",
  description: "Pushes feat/checkout-v2.",
  state: "approval-requested",
  toolName: "push_branch",
  input: { branch: "feat/checkout-v2" },
};

export function PushApproval() {
  return (
    <AIConfirmation
      data={push}
      onEvent={(event: ElementEvent) => {
        if (event.action === "aiux.approval.resolve") {
          resolveApproval(String(event.payload.approvalId), String(event.payload.decision));
        }
      }}
    />
  );
}
```

After the reader answers, send the new state: `approval-responded` while the action runs, then `output-available` if it succeeded or `output-denied` if the reader refused. The trace line then records the answer.

## Composing with slot components

To show a resolved approval without the buttons, use the result line on its own. On web it is `ConfirmationResult`:

```tsx check
import { ConfirmationResult } from "@beyond-digital/aiux-web/elements";

export function DeployExpired() {
  return <ConfirmationResult title="Expired: Deploy the web bundle to production?" approved={false} />;
}
```

On Compose, `aieConfirmationPresentation` builds the line from the data and `AIEConfirmationResult` draws it:

```kotlin check
import aiux.elements.elements.AIEConfirmationResult
import aiux.elements.elements.aieConfirmationPresentation
import aiux.elements.model.AIEConfirmationData
import aiux.elements.model.AIEConfirmationState
import androidx.compose.runtime.Composable

@Composable
fun DeployExpired() {
    val data = AIEConfirmationData(
        id = "ap-105",
        title = "Deploy the web bundle to production?",
        state = AIEConfirmationState.OUTPUT_DENIED,
        approved = false,
        resolvedLabel = "Expired",
    )
    val presentation = aieConfirmationPresentation(data)
    if (presentation != null) {
        AIEConfirmationResult(presentation = presentation)
    }
}
```

SwiftUI and Expo have no public slot view for this element. Use `AIEConfirmationView` or `AIConfirmation`.

## Open state and animation

The element has no open state and nothing to expand. The prompt stays visible until it is answered, and the resolved result is a single trace line. The title stays on one line, so a long prompt does not push the answer out of view.

## States

| State | Data | What the reader sees |
| --- | --- | --- |
| Approval requested | `state: "approval-requested"` | The prompt: title, description, "Tool: <name>" when `toolName` is set, the `input` in a code block, and Deny and Approve. |
| Approval responded | `state: "approval-responded"` | "Approved: <title>" with a running status, until the output arrives. If `approved` is `false`, "Denied: <title>". |
| Output available | `state: "output-available"` | "Approved: <title>" when `approved` is `true` or not set. "Denied: <title>" when `approved` is `false`. |
| Output denied | `state: "output-denied"` | "Denied: <title>". |
| Expired | `state: "output-denied"`, `resolvedLabel: "Expired"` | "Expired: <title>". The label replaces "Approved" or "Denied". |

`approved` is treated as `true` unless it is `false`. The buttons disable after one press in the current view only. A prompt shown again after a reload can still be answered, so the host must reject late or repeated answers (see below).

## Approval handling

The prompt shows what the reader approves: the title, the description, the tool name when set, and the input above the buttons. Hosts must keep it honest:

- **Describe the real action.** The title and description should match what runs, and `input` should be the exact arguments.
- **Keep secrets out.** `input` is displayed as text.
- **Treat the event as a request.** Check that `approvalId` matches a pending approval you issued, that it is not expired or already answered, and that `decision` is `approved` or `rejected`.
- **Act after recording the answer.** Do the action on the server after the decision is stored, not on the client press.
- **Expire old prompts.** When an approval times out, update the record and send `output-denied` with `resolvedLabel: "Expired"`.

## Events

| Action | Payload | What the host should do |
| --- | --- | --- |
| `aiux.approval.resolve` | `approvalId`, `decision` (`"approved"` or `"rejected"`), `messageId?`, `partId?` | Validate `approvalId` and `decision`, record the answer, then perform or skip the action. Send the next state. |

Both buttons disable after one press.

## Behaviour and accessibility

- Deny and Approve are text buttons. Touch targets are at least 44 pt on Apple platforms and 48 dp on Android.
- The resolved line says "Approved" or "Denied" in words. The check and cross icons only add to the text.
- Approving gives a haptic on Apple platforms.
- The element has no height animation, so reduced motion changes nothing here.

Reference: [Confirmation API](../reference/confirmation.md).
