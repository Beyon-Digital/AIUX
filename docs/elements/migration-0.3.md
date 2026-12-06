# Migration to 0.3: element libraries and protocol 0.2

This guide lists what changed when the element libraries landed. These changes
ship in release `0.3.0`.

Upgrading from 0.3.1: read [Changes in 0.3.2](#changes-in-032). Upgrading from 0.3.0: read
[Changes in 0.3.1](#changes-in-031) first.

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

## Changes in 0.3.1

Fixes to 0.3.0. Check the web and Expo notes before upgrading: some change what a
host sees.

### Web: design tokens

The stylesheet no longer declares `--background`, `--primary` and the other
tokens on `:root` and `.dark`, so it no longer overwrites your page's variables.
Defaults are declared as `--aie-default-*` on element roots, portals (`.aie`) and
conversations (`.aiux`), and read as `var(--background,
var(--aie-default-background))`. See [theming](guides/theming.md#web).

- A property you set on `:root` or a container still applies, now whatever the
  load order. It also wins over AIUX's dark defaults: set it for `.dark` too.
- Elements now pick up same-named properties your app defines anywhere above
  them. They must be complete colours.
- Your own CSS cannot read AIUX's values from these names outside AIUX any more.
  Define them yourself.
- Parts from `@beyond-digital/aiux-web/ui` used on their own need an ancestor
  with the `aie` class.
- The stylesheet no longer declares Tailwind's theme variables (`--spacing`,
  `--text-sm`, `--font-sans` and so on) on `:root`. Utilities read your values if
  you define them, and the Tailwind defaults otherwise.
- In a shadow root, add the stylesheet as it is. Rewriting `:root` to `:host` is
  no longer needed.

### Expo

- iOS: an element's height is now applied through the component's style, from the
  `onContentSize` event, instead of a synchronous native write. Long lists mount
  without one commit per element. The height arrives one event later, and a
  `height` in `style` now overrides the measured one.
- A remounted element starts from the last height measured for the same data and
  theme.
- Expo web: forcing `colorScheme: "dark"` now sets the dark tokens inline, as
  forcing light already did.
- Expo SDK 58 with React Native 0.88 is an accepted peer.

### Android

- Element views in lists with clipped subviews no longer stay blank.
- Expo views React drops are now freed. They stayed in memory as long as their
  screen or activity did, so a long list of elements could run out of memory.
- `AIEAttachment` shows images with `file:`, `content:`, `data:`, `http:` and
  `https:` URLs. Web addresses are now fetched from the device, as on web and
  SwiftUI; this needs the app's internet permission.
- The composer's focus ring is drawn inside its edge.
- The bindings AAR ships the R8 keep rules it needs.

### iOS

- The Expo package ships the Rust core as a dynamic `AIUXCoreFFI.framework`,
  which fixes a link failure with React Native built from source.
- The framework has a privacy manifest (file timestamps, `C617.1`), and its
  device dSYM ships in `AIUXCoreFFI.dSYMs/`.
- A composer at its maximum height no longer shows half of the next line.

## Changes in 0.3.2

Three additive surface fields, one rendering change, and a few look-and-feel changes. Nothing is removed,
but **a host that sends the new fields needs the 0.3.2 core**: the 0.3.1 core
rejects them and drops the whole surface.

### Surface fields (the core, SwiftUI, web)

- `image.size` (`sm`, `md`, `lg`) draws a fixed square, cropped to fill. With
  `radius: "full"` it is a circle.
- `list.plain` draws a list's rows without a bullet or number.
- `listItem.avatar` draws a picture as a circle in place of the row's icon. It takes
  the same URIs as `image`. An inline `data:image/…` URI needs no fetch, so a host
  can send a picture that sits behind a sign-in.

`actions.alignment` was already accepted. SwiftUI and web now draw an `actions` node that
sets it as one compact row, aligned that way, instead of the theme's own layout.

Compose reads `list.plain` and keeps the row's icon until it draws images. Flutter
reads `list.plain`; it does not draw `listItem` yet.

### Hosts

- A host can set the composer and the fonts the elements use.
- iOS surface buttons follow the theme's shape and label colour, and secondary text
  in Expo on iOS uses `mutedForeground`.
- Message actions and glass surface styling for the conversation views.

Before upgrading: a host that sends `image.size`, `list.plain` or `listItem.avatar` to a
0.3.1 core has its surface rejected, so send them only after the core is on 0.3.2.
