# Semantic actions

Renderers never mutate the session — every interactive control emits an
`AIUXAction` (`{id, payload}`) that **your host routes**. This is the full
vocabulary a renderer can emit, and what to implement for each.

The canonical ids and payload fields live in
[`design/actions.json`](../../design/actions.json). Element libraries emit the
same pair as `{action, payload}`.

## Renamed actions

| Old | Canonical | Change |
| --- | --- | --- |
| `aiux.composer.submit` | `aiux.composer.send` | Web no longer emits `submit`. Payload `{text}` is now `{text, attachmentIds, modelId?, effortId?}`. |
| `aiux.approval.approve` / `.reject` | `aiux.approval.resolve` | One id, with `{approvalId, decision: "approved" \| "rejected"}`. |

Web emits only the canonical ids. Other renderers may still emit the old ones,
so route both until every renderer you ship has moved.

## Composer

| Action | Emitted when | Payload | Host should |
| --- | --- | --- | --- |
| `aiux.composer.send` | Send button or Enter | `{text, attachmentIds, modelId?, effortId?}` | Prompt the agent → start a run |
| `aiux.composer.cancel` | Stop button while a run is active | — | Emit `run.cancelled`, stop the stream |
| `aiux.composer.change` | Every draft edit | `{text}` | Optional: persist the draft. Ignore otherwise |
| `aiux.composer.attach` | `+` attach button | Web: `{files}` after its picker or a drop. Elements and native: — | Upload the files, or open your picker |
| `aiux.composer.attachment.remove` | Remove on a staged attachment | `{attachmentId}` | Drop it from the draft |
| `aiux.model.select` | Model menu | `{modelId}` | Use it for the next run |
| `aiux.effort.select` | Effort menu | `{effortId}` | Use it for the next run |
| `aiux.suggestion.select` | Suggestion pressed | `{suggestionId, prompt}` | Send the prompt |
| `aiux.composer.tools` | Native tools toggle | — | Toggle your tools UI |
| `aiux.composer.dictate` | Native mic button | — | Toggle dictation |
| `aiux.composer.voice` | Native voice-mode affordance | — | Enter voice mode |
| `aiux.composer.docs` | Example's custom docs tool | — | Custom — yours |

While a run is active the web composer shows Stop in place of Send, and Enter
does not send.

## Approvals

| Action | Emitted when | Payload | Host should |
| --- | --- | --- | --- |
| `aiux.approval.resolve` | Approve or Deny on a pending gate | `{approvalId, decision}` — `"approved"` or `"rejected"` | Emit `approval.resolved {approvalId, resolution: {decision}}`, continue the run if approved |

## Checkpoints, messages and elements

| Action | Emitted when | Payload | Host should |
| --- | --- | --- | --- |
| `aiux.checkpoint.restore` | Restore on a checkpoint | `{checkpointId}` | Roll your state back to it. The web renderer sends the part id |
| `aiux.message.copy` | Copy in a message footer | `{messageId}` | Optional: record it |
| `aiux.message.retry` | Retry in a message footer | `{messageId}` | Regenerate the reply |
| `aiux.message.edit` | Edit in a message footer | `{messageId}` | Load the message into your editor |
| `aiux.message.feedback` | Good or bad | `{messageId, value}` | Record the rating |
| `aiux.file.select` | File tree row | `{path}` | Show the file |
| `aiux.link.open` | Markdown link | `{url}` | Optional: record it |
| `aiux.stacktrace.openFrame` | File reference in a stack trace | `{file, line?, column?}` | Open the file |
| `aiux.terminal.clear` | Clear on a terminal | — | Clear the output you hold |

## Errors & entities

| Action | Emitted when | Payload | Host should |
| --- | --- | --- | --- |
| `aiux.error.retry` | Retry affordance on a failed run/message | `{messageId, code?}` (web error parts add `partId`; native may send `runId`) | Re-run: new `run.started`, replay |
| `aiux.artifact.open` | Artifact preview tapped | `{artifactId}` | Open/navigate to the artifact |
| `aiux.citation.open` | Source or inline citation opened | `{sourceId, url}` (native may send `citationId`) | The web element already follows http(s) links; handle other schemes |
| `aiux.attachment.open` | Attachment tapped | `{attachmentId}` — the part id when the attachment has none | Preview/open. The web renderer does not follow the URI itself |
| `aiux.image.open` | Inline image tapped | `{url}` | Preview/open |

## Context bar

| Action | Emitted when | Payload | Host should |
| --- | --- | --- | --- |
| `aiux.context.add` | `+` in context bar | — | Add entity to next `run.started` context |
| `aiux.context.open` | Entity chip tapped | `{entityId}` | Navigate to the entity |
| `aiux.context.remove` | Remove affordance | `{entityId}` | Drop it from context |

## Surfaces

Field changes inside a generated surface:

| Action | Payload |
| --- | --- |
| `aiux.surface.input` / `.input.change` | `{surfaceId, nodeId, value}` |
| `aiux.surface.select.change` | `{surfaceId, nodeId, value}` |
| `aiux.surface.checkbox.change` | `{surfaceId, nodeId, value}` |
| `aiux.surface.radio.change` | `{surfaceId, nodeId, value}` |
| `aiux.field.change` | `{fieldId?, value}` — legacy field-level |

`form` submit buttons emit the button's `action` with collected `fields` in
the payload — often a host-defined id (that's the point of forms: the agent
authors the action name; see [surfaces](surfaces.md#forms)).

`aiux.unresolved` — fallback emitted when a surface `action` references a
node that can't be resolved; treat as a no-op worth logging.

## Routing pattern

```ts
onAction={(action) => {
  switch (action.id) {
    case "aiux.composer.send":
      return controller.sendMessage(action.payload?.text);
    case "aiux.suggestion.select":
      return controller.sendMessage(action.payload?.prompt);
    case "aiux.composer.cancel":   return controller.cancelRun();
    case "aiux.approval.resolve":
      return controller.resolveApproval(
        action.payload?.approvalId, action.payload?.decision);
    // Renderers that have not moved to `resolve` yet.
    case "aiux.approval.approve":  return controller.resolveApproval(action.payload?.approvalId, "approved");
    case "aiux.approval.reject":   return controller.resolveApproval(action.payload?.approvalId, "rejected");
    case "aiux.checkpoint.restore": return controller.restore(action.payload?.checkpointId);
    case "aiux.composer.change":   return;
    case "aiux.error.retry":       return controller.retryRun();
    case "aiux.composer.attach":   return openPicker();
    case "aiux.composer.tools":    return toggleTools();
    case "aiux.composer.dictate":  return toggleDictation();
    case "aiux.surface.input.change":
    case "aiux.surface.select.change":
    case "aiux.surface.checkbox.change":
    case "aiux.surface.radio.change":
      return controller.updateField(action.payload);
    default:                       return controller.customAction(action);
  }
}}
```

The example's full router:
[`examples/expo/src/DemoController.ts`](../../examples/expo/src/DemoController.ts)
(691 lines — covers every id above plus the scripted mock flow). Compose
constant names: [`AIUXActions`](../api/compose.md#actions--aiuxactions-constants).

## Rules

- **Payload access**: JS payloads are plain objects; Compose payloads are
  `JsonObject` (`action.payload["text"]?.jsonPrimitive?.content`);
  Swift `AIUXAction.payload` is `AIUXJSONValue`.
- **Your action ids are yours**: buttons/forms inside surfaces and custom
  composer tools emit whatever `id` you authored — route them to your own
  features (navigation, app actions, follow-up prompts).
- **Never dispatch an event just because a control was tapped** — actions
  describe *intent*; the core only learns what your host decides to emit.
