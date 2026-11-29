# Live demo script

`scenario.json` drives the native demo apps. Both apps play the same script
through the real Rust core, so what you see is the session-driven
`AIConversation` rendering protocol 0.2 events as they arrive.

## Format

```json
{
  "title": "AIUX live demo",
  "intro": [ <step> ],
  "turns": [
    {
      "id": "export-bug",
      "label": "Debug the export",
      "prompt": "Why is the nightly export dropping rows?",
      "steps": [ <step> ],
      "onApprove": [ <step> ],
      "onReject": [ <step> ]
    }
  ]
}
```

A step is one of:

```json
{ "delayMs": 300, "type": "part.added", "payload": { } }
{ "delayMs": 0, "stream": { "messageId": "a-{n}", "partId": "t-{n}", "text": "...", "chunkChars": 6, "everyMs": 30 } }
```

`stream` expands to `text.delta` events of at most `chunkChars` characters
(never splitting a character), one every `everyMs` milliseconds.

## Player rules

- The player creates the session, then plays `intro` (no user message, no run).
- To start turn number `n` (1, 2, ...): dispatch the user `message.created` and
  its text part, then `run.started` with run id `run-{n}`, then the turn's
  `steps`. Every string in a step has `{n}` replaced by the turn number and
  `{prompt}` by the reader's text.
- The player stamps `eventId`, `sessionId`, contiguous `sequence`, `timestamp`
  and `protocolVersion` `"0.2"`.
- A turn with `onApprove` and `onReject` ends its `steps` with
  `approval.requested`. The player waits for `aiux.approval.resolve`
  `{approvalId, decision}`, dispatches `approval.resolved`, then plays the
  matching branch.
- The last step of every finished path is `run.completed` for `run-{n}`.
- Sent text picks the turn whose `prompt` matches exactly (a pressed
  suggestion), otherwise the next turn in order, wrapping around. A second send
  while a run is active is ignored.
- `aiux.composer.cancel`: stop all timers, resolve a pending approval with
  decision `expired`, dispatch `run.cancelled` and mark streaming messages
  cancelled.
- `aiux.checkpoint.restore`: restart the demo from the beginning.
- `aiux.error.retry`: run the same turn again.
- Other actions are shown briefly in the app (action id and payload), so the
  reader can see what the host receives.

## What the script must show

Across the turns: reasoning that streams then closes; markdown with a code
block and inline citations; a plan whose steps progress; a task; chain of
thought; a tool call needing approval (both branches); a tool that fails;
sources; a terminal that streams output; test results; a stack trace; a file
tree; a queue; a subagent; a checkpoint; suggestions; an attachment; token
usage on `run.completed` (context meter).
