# Migration to 0.3: element libraries and protocol 0.2

This guide lists what changed when the element libraries landed. The workspace
packages in this tree are at `0.2.0-rc.1`; the 0.3 name is the release that
ships them. Check your release notes for the final version number.

Summary of the breaking changes:

| Area | Before | Now |
| --- | --- | --- |
| iOS minimum | iOS 16 (quickstart) | iOS 18 |
| macOS minimum | macOS 13 (quickstart) | macOS 15 |
| React (web) | 18.3+ | React 19 |
| Composer send | `aiux.composer.submit` (web) | `aiux.composer.send` |
| Approval actions | `aiux.approval.approve` / `aiux.approval.reject` | `aiux.approval.resolve` with `decision` |
| Element CSS | `aiux-*` classes only | `aie` classes and `data-slot` attributes for elements |
| Protocol version | `"0.1"` | `"0.2"` (core accepts both) |

## Platform minimums

- **SwiftUI.** `AIUXElements` and `AIUXSwiftUI` declare iOS 18 and macOS 15 in
  [`Package.swift`](../../renderers/swiftui/Package.swift). Raise your app's
  deployment target before adding the package. The earlier quickstart said
  iOS 16 and macOS 13; that was wrong.
- **Web.** `@beyond-digital/aiux-web` declares `react` and `react-dom` as peers
  `>=19`. The earlier API reference said 18.3+. Upgrade React before upgrading the
  renderer.
- **Expo.** `@beyond-digital/aiux-expo` requires Expo SDK 57 and React Native
  0.86.
- **Compose.** The element module sets `minSdk` 24.

## Composer send

The composer now emits `aiux.composer.send`. The web `AIComposer` and the element
`prompt-input` no longer emit `aiux.composer.submit`.

Before:

```ts
if (action.id === "aiux.composer.submit") {
  send(String(action.payload.text ?? ""));
}
```

After:

```ts
if (action.id === "aiux.composer.send") {
  // payload: { text, attachmentIds, modelId?, effortId? }
  send(String(action.payload.text ?? ""), action.payload.attachmentIds ?? []);
}
```

- `aiux.composer.attach` is unchanged.
- `aiux.composer.cancel` is emitted while a reply is streaming, when the stop
  button is pressed. Handle it to stop the run.
- The payload now includes `attachmentIds`, and `modelId` and `effortId` when a
  model or effort is selected.

The vocabulary is in [`design/actions.json`](../../design/actions.json) and
[the actions guide](../guides/actions.md).

## Approval actions

`aiux.approval.approve` and `aiux.approval.reject` are replaced by one action,
`aiux.approval.resolve`, with a `decision` field.

| Before | After |
| --- | --- |
| `aiux.approval.approve` with `{ approvalId }` | `aiux.approval.resolve` with `{ approvalId, decision: "approved" }` |
| `aiux.approval.reject` with `{ approvalId }` | `aiux.approval.resolve` with `{ approvalId, decision: "rejected" }` |

```ts
case "aiux.approval.resolve": {
  const approved = action.payload.decision === "approved";
  return controller.resolveApproval(String(action.payload.approvalId), approved ? "approved" : "rejected");
}
```

Affected places:

- Legacy `AIApproval` on web and the element `confirmation` and `tool`
  (approval state) on web, SwiftUI and Compose.
- Compose: use `AIUXActions.APPROVAL_RESOLVE`. The earlier API reference listed
  `APPROVAL_APPROVE` and `APPROVAL_REJECT`; those no longer exist.
- SwiftUI: `AIEToolDecision` has the raw values `approved` and `rejected`.
- The Expo example controller ([`DemoController.ts`](../../examples/expo/src/DemoController.ts))
  still has `aiux.approval.approve` and `aiux.approval.reject` cases next to
  `aiux.approval.resolve`. Remove the old cases once your host sends only the new id.

## CSS classes

- **Element views** (`@beyond-digital/aiux-web/elements`) render with an `aie`
  root class and `data-slot` attributes such as `data-slot="chat"`. Their styles
  come from `elements.css`, which `styles.css` includes. Target `data-slot`
  values rather than internal class names.
- **Legacy components** (`AIMessage`, `AIApproval`, `AIComposer`, and so on)
  keep their `aiux-*` classes, for example `.aiux-msg`, `.aiux-approval`,
  `.aiux-tool` and `.aiux-btn`. Those rules are still in `styles.css`, so existing
  overrides keep working on legacy components. They do not style element views.
- **Colour variables.** Element views read the shadcn-style custom properties from
  `tokens.css` (`--background`, `--primary`, `--muted-foreground`, and so on).
  The legacy `themeCssVars()` output uses `--aiux-*` names. Override the element
  variables on `:root` or on a scoped container, as described in the
  [overview](README.md#theme-with-design-tokens).

## Protocol 0.2

The protocol version is `"0.2"`. Changes are additive
([ADR 0008](../adr/0008-protocol-0.2.md)).

- **Acceptance.** The core accepts `"0.1"` and `"0.2"`. It rejects any other
  value as `unsupported`.
- **Stamping.** `createEventFactory` stamps `"0.2"` on the envelope and in each
  payload. Hand-built envelopes should use `"0.2"` as well.
- **Replay.** Existing 0.1 event streams and persisted state replay unchanged.
- **Downgrade.** Serialising writes `"0.2"`, so a 0.1 build cannot restore state
  saved by 0.2. A 0.1 core also rejects 0.2 events. Upgrade the core and every
  producer together.
- **New part kinds.** `reasoning`, `steps` (with a `variant` for chain of thought,
  plan, task, queue and subagent), `checkpoint`, `suggestions`, `fileTree`,
  `stackTrace`, `terminal` and `testResults`. Renderers that do not know a kind
  must degrade it, not fail.
- **Streaming.** `text.delta` also appends to `reasoning.text` and
  `terminal.output`.
- **Tool input.** `tool.progress` gains `input`, which replaces `Tool.input`.
  `progress` is now optional; an event must carry `input` or `progress`, or both.
- **Usage.** `run.completed` gains `usage`, stored on `Run.usage`. Without it, any
  usage already on the run is kept.
- **Attachments.** `Attachment` gains `state`, `progress` (0 to 1) and
  `errorText`. The reducer rejects progress outside 0 to 1, and `steps` items
  nested more than 32 levels deep.
- **Unknown fields.** 0.1 data that used `usage`, `state`, `progress` or
  `errorText` as unknown fields with a different shape now fails to parse.
- **Fixtures.** The conformance fixtures stay on `"0.1"` as the compatibility gate.

The wire schemas are in [the protocol API reference](../protocol/api-reference.md).

## Checklist

1. Raise the iOS deployment target to 18 and the macOS target to 15.
2. Upgrade React to 19 for the web renderer.
3. Replace `aiux.composer.submit` with `aiux.composer.send`, and read
   `attachmentIds`.
4. Replace the two approval actions with `aiux.approval.resolve` and branch on
   `decision`.
5. Move element overrides from `aiux-*` classes to `data-slot` selectors and
   `--background`-style variables.
6. Upgrade the core and every event producer to protocol `"0.2"` together.
7. Run the gallery for your platform to check the elements you use (see the
   [overview](README.md#run-the-galleries)).
