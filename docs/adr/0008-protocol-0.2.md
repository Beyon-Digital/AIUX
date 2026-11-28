# ADR 0008: Protocol 0.2 — parts for the element libraries

- Status: Accepted
- Date: 2026-11-28

## Context

The element libraries (`adapters/shared/src/elements.ts`) render reasoning,
plans, terminals, test runs and more. Protocol 0.1 could only express them as
text or surfaces, so renderers had nothing typed to stream into.

## Decision

All changes are additive. `protocolVersion` becomes `"0.2"`; the core accepts
`"0.1"` and `"0.2"` and rejects everything else as `unsupported`. Schemas stay
in `protocol/schemas/v1/`.

- New part kinds: `reasoning`, `steps`, `checkpoint`, `suggestions`,
  `fileTree`, `stackTrace`, `terminal`, `testResults`. One `steps` kind with a
  `variant` covers chain of thought, plan, task, queue and subagent, because
  they share one data shape.
- `text.delta` also appends to `reasoning.text` and `terminal.output`.
- `tool.progress` gains `input`, which replaces `Tool.input`. `progress`
  becomes optional; an event must carry at least one of the two.
- Once any approval references a tool through `toolId`, whatever its status,
  an event that would change that tool's `input` is rejected as
  `invalidEvent`. Repeating the current input is accepted. This keeps the
  executed input equal to the input shown for approval.
- `run.completed` gains `usage`, stored on `Run.usage`. Without it, any usage
  already on the run is kept.
- `Attachment` gains `state`, `progress` and `errorText`.
- The reducer rejects part attachments whose `progress` is outside `0..1`, and
  `steps` items nested more than 32 deep. The depth bound keeps every applied
  state within the JSON recursion limit on restore.

Existing conformance fixtures stay on `"0.1"` as the compatibility gate.

## Consequences

- 0.1 event streams and persisted state replay and restore unchanged.
  Serializing writes `"0.2"`, so a 0.1 build cannot restore it.
- A 0.1 core rejects 0.2 events. `createEventFactory` now stamps `"0.2"`, so
  upgrade the core together with the producers.
- `usage` on a run and `state`, `progress`, `errorText` on an attachment are
  now typed but parsed leniently. A value of another shape stays untyped,
  round-trips unchanged and never fails parsing. On `run.completed` such a
  `usage` is ignored, as 0.1 ignored it. On a 0.1 event, an attachment
  `progress` outside `0..1` is also kept untyped instead of rejected.
  Renderers must tolerate these values.
- Producers must finish streaming a tool's `input` before requesting approval
  for it.
- Renderers that do not know a new part kind must degrade it, not fail.
