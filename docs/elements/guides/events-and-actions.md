# Events and actions

Every interaction leaves an element as one event:

```ts
{ action: "aiux.composer.send", payload: { text: "Hello", attachmentIds: [] } }
```

Elements never run an action themselves. They report it, and the host decides
what it means: send a message, resolve an approval, open a file. An element
may also do a small local thing first, such as copying text or disabling a
button after one press. The table says which.

The catalogue of action ids is [`design/actions.json`](../../../design/actions.json).
Every id in it is listed below. Hosts should ignore ids they do not handle.

## Shape per platform

| Platform | Event type | Payload |
| --- | --- | --- |
| Web | `ElementEvent` from `@beyond-digital/aiux-protocol-types/elements` | `Record<string, unknown>`. Read values with `String(...)` or a type check |
| SwiftUI | `AIEEvent` | `[String: AIEJSONValue]`. Match `.string(let value)?` |
| Compose | `AIEEvent` | `JsonObject`. Read with `jsonPrimitive` |
| Expo | `ElementEvent` | Parsed from JSON. A missing or malformed payload becomes `{}` |

Chat adds `messageId` and `partId` to every event raised by a message part, so
you can find the target.

## Every action

Payload keys marked `?` are optional. "Element does" lists what happens inside
the element before or instead of your handler.

| Action | Emitted by | Payload | Element does | Expected host response |
| --- | --- | --- | --- | --- |
| `aiux.composer.send` | Composer (`prompt-input`, `chat`) | `text`, `attachmentIds`, `modelId?`, `effortId?` | Trims text on web. Clears its draft | Start a run: add the user message, set status to `submitted`, send to the model with the selected model and effort |
| `aiux.composer.cancel` | Composer while streaming (stop button) | none | Shows the stop control | Abort the run and set status to `ready` or `error` |
| `aiux.composer.change` | Composer, on every edit | `text` | Keeps its own draft | Optional. Only needed if you mirror the draft |
| `aiux.composer.attach` | Attach button | none | Nothing beyond the event | Open a file picker. Add attachments with state `uploading` and update progress |
| `aiux.composer.attachment.remove` | Remove control on a composer attachment | `attachmentId` | Nothing beyond the event | Remove the attachment from your list |
| `aiux.model.select` | `model-selector` menu | `modelId` | Shows the selected model | Store it and pass it with the next `aiux.composer.send` |
| `aiux.effort.select` | `model-selector` effort menu | `effortId` | Shows the selected effort | Store it and pass it with the next `aiux.composer.send` |
| `aiux.approval.resolve` | `tool` (approval state), `confirmation` | `approvalId`, `decision` (`approved` or `rejected`), `messageId?`, `partId?` | Disables both buttons after one press | Resolve the pending approval in the agent, then update the tool to `approval-responded`, and later to output or `output-denied`. Enforce one decision per `approvalId` |
| `aiux.checkpoint.restore` | `checkpoint` | `checkpointId`, `messageId?`, `partId?` | Nothing beyond the event | Restore the conversation to that checkpoint |
| `aiux.suggestion.select` | `suggestion` | `suggestionId`, `prompt`, `messageId?`, `partId?` | Nothing beyond the event | Send `prompt` as a user message. `prompt` falls back to the label |
| `aiux.file.select` | `file-tree` row | `path`, `messageId?`, `partId?` | Marks the row selected | Open or reveal the file. Check the path is inside the workspace |
| `aiux.citation.open` | `inline-citation`, `sources`, citations in markdown | `sourceId`, `url`, `messageId?`, `partId?` | Web: the link is a real anchor (http and https only), so the browser opens it in a new tab. Native: nothing is opened | Native: open the URL. Web: record the event if needed |
| `aiux.link.open` | Links in markdown | `url`, `messageId?`, `partId?` | Web: the anchor opens in a new tab. Native: nothing is opened | Native: open the URL after your own checks. Web: record it if needed |
| `aiux.attachment.open` | Attachment on a message or composer | `attachmentId` | Nothing beyond the event | Preview or download the attachment |
| `aiux.message.copy` | Message footer, long-press menu on native | `messageId` | Web: copies the message text itself. Native: nothing beyond the event | Native: copy the message text from your data |
| `aiux.message.retry` | Message footer | `messageId` | Nothing beyond the event | Regenerate the reply |
| `aiux.message.edit` | Message footer | `messageId` | Nothing beyond the event. The element does not edit | Start editing: put the message text in an editor you own |
| `aiux.message.feedback` | Message footer (good, bad) | `messageId`, `value` (`good` or `bad`) | Toggles the selected state | Store the feedback and send `feedback` back in the message data |
| `aiux.stacktrace.openFrame` | Frame in `stack-trace` | `file`, `line?`, `column?`, `messageId?`, `partId?` | Nothing beyond the event | Open the file at the position in your editor. Validate `file` first |
| `aiux.terminal.clear` | Clear button on `terminal` | `messageId?`, `partId?` | Nothing beyond the event | Clear the output in your data |
| `aiux.error.retry` | Retry under a message error | `messageId`, `code?` | Nothing beyond the event | Retry the request that failed |

The legacy session-driven `AIConversation` also emits a few actions that are not
in this catalogue, such as `aiux.artifact.open`, `aiux.surface.input` and
`aiux.context.add`. They belong to the protocol surfaces, not to the element
libraries. See [migration to 0.3](../migration-0.3.md).

## Handler examples

Each example compiles on its own. The host functions are stubs; replace them
with your own.

### Web

```tsx check
import type { ElementEvent } from "@beyond-digital/aiux-protocol-types/elements";

let selectedModelId: string | undefined;

function sendMessage(text: string, modelId: string | undefined): void {
  void text;
  void modelId;
}
function cancelRun(): void {}
function resolveApproval(approvalId: string, approved: boolean): void {
  void approvalId;
  void approved;
}
function restoreCheckpoint(checkpointId: string): void {
  void checkpointId;
}
function saveFeedback(messageId: string, value: string): void {
  void messageId;
  void value;
}

export function handleEvent(event: ElementEvent): void {
  const { payload } = event;
  switch (event.action) {
    case "aiux.composer.send":
      sendMessage(String(payload.text ?? ""), selectedModelId);
      break;
    case "aiux.composer.cancel":
      cancelRun();
      break;
    case "aiux.model.select":
      selectedModelId = String(payload.modelId);
      break;
    case "aiux.approval.resolve":
      resolveApproval(String(payload.approvalId), payload.decision === "approved");
      break;
    case "aiux.checkpoint.restore":
      restoreCheckpoint(String(payload.checkpointId));
      break;
    case "aiux.message.feedback":
      saveFeedback(String(payload.messageId), String(payload.value));
      break;
    default:
      break;
  }
}
```

### SwiftUI

Keep state in a class, because a file-level `var` is not allowed here.

```swift check
import AIUXElements

final class ConversationHost {
    var selectedModelID: String?

    func handle(_ event: AIEEvent) {
        switch event.action {
        case "aiux.composer.send":
            if case .string(let text)? = event.payload["text"] {
                sendMessage(text, modelID: selectedModelID)
            }
        case "aiux.composer.cancel":
            cancelRun()
        case "aiux.model.select":
            if case .string(let id)? = event.payload["modelId"] {
                selectedModelID = id
            }
        case "aiux.approval.resolve":
            if case .string(let id)? = event.payload["approvalId"],
               case .string(let decision)? = event.payload["decision"] {
                resolveApproval(id, approved: decision == "approved")
            }
        case "aiux.checkpoint.restore":
            if case .string(let id)? = event.payload["checkpointId"] {
                restoreCheckpoint(id)
            }
        case "aiux.citation.open", "aiux.link.open":
            if case .string(let url)? = event.payload["url"] {
                openLink(url)
            }
        default:
            break
        }
    }

    private func sendMessage(_ text: String, modelID: String?) {}
    private func cancelRun() {}
    private func resolveApproval(_ approvalID: String, approved: Bool) {}
    private func restoreCheckpoint(_ checkpointID: String) {}
    private func openLink(_ url: String) {}
}
```

### Compose

```kotlin check
import aiux.elements.foundation.AIEEvent
import kotlinx.serialization.json.jsonPrimitive

fun sendMessage(text: String) {}
fun cancelRun() {}
fun resolveApproval(approvalId: String, approved: Boolean) {}

fun handle(event: AIEEvent) {
    when (event.action) {
        "aiux.composer.send" ->
            sendMessage(event.payload["text"]?.jsonPrimitive?.content ?: "")
        "aiux.composer.cancel" -> cancelRun()
        "aiux.approval.resolve" -> resolveApproval(
            approvalId = event.payload["approvalId"]?.jsonPrimitive?.content ?: "",
            approved = event.payload["decision"]?.jsonPrimitive?.content == "approved",
        )
    }
}
```

### Expo

Expo element views report the same events. This example handles one approval.

```tsx check
import { AITool } from "@beyond-digital/aiux-expo/elements";
import type { ElementEvent, ToolData } from "@beyond-digital/aiux-expo/elements";

const tool: ToolData = {
  id: "t1",
  name: "search",
  state: "approval-requested",
  input: { query: "release notes" },
  approval: { id: "ap-1", title: "Run search?" },
};

function resolveApproval(approvalId: string, approved: boolean): void {
  void approvalId;
  void approved;
}

export function ApprovalCard() {
  return (
    <AITool
      data={tool}
      onEvent={(event: ElementEvent) => {
        if (event.action === "aiux.approval.resolve") {
          resolveApproval(String(event.payload.approvalId), event.payload.decision === "approved");
        }
      }}
    />
  );
}
```

## Rules for handlers

- **Resolve approvals once.** The buttons disable after one press on web, but
  your side must still accept only the first decision for an `approvalId`.
- **Do not trust the payload.** Ids and paths come from the agent's data. Check
  them against your own records before you act (see [security](security.md)).
- **Echo the ids back.** Use `messageId`, `partId`, `approvalId`, `checkpointId`
  and `attachmentId` as given. Do not rebuild them from indexes.
- **Keep the elements stateless.** After an action, update the data you pass in.
  The element shows what the data says, not what the event implied.
