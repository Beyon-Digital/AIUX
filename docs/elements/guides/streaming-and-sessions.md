# Streaming and sessions

There are two ways to drive the element views from a live reply. Pick one per
screen.

| Approach | You own | Use it when |
| --- | --- | --- |
| **A. Element data from your own state** | The conversation, as `ChatData` or one element's data | You already have a state store, or you render one element (a tool call, a plan) rather than a whole chat |
| **B. Session core with `AIConversation`** | The protocol events; the core keeps the state | You want replay, persistence, idempotent event handling and the protocol's tool and approval lifecycle, with the whole screen drawn for you |

You can also use the session core and still draw with element views. Web does
this with `toChatData(snapshot)`, which maps a snapshot to the same element data
that approach A uses.

## A. Element data from your own state

Element data is plain data. Each update is a new object. The views re-render
from what they are given and keep only local state (open rows, the draft).

The example below turns a list of turns into `ChatData`. A turn that is still
arriving is marked `streaming`, and the chat status tells the composer whether to
show its stop control.

```tsx check
import type { ChatData, ChatStatus, MessageData } from "@beyond-digital/aiux-protocol-types/elements";

export type Turn = {
  id: string;
  role: "user" | "assistant";
  text: string;
  done: boolean;
};

export function toChat(turns: readonly Turn[], status: ChatStatus): ChatData {
  return {
    status,
    messages: turns.map((turn): MessageData => ({
      id: turn.id,
      role: turn.role,
      text: turn.text,
      streaming: !turn.done,
    })),
    input: {
      placeholder: "Send a message",
      status: status === "streaming" ? "streaming" : "ready",
    },
  };
}
```

Feed it from a stream by updating the turn that is streaming:

```ts
// Host code. Each delta replaces the state, so the view re-renders.
setTurns((turns) =>
  turns.map((turn) =>
    turn.id === activeId ? { ...turn, text: turn.text + delta } : turn,
  ),
);
```

Rules for this approach:

- Mark the message `streaming: true` while text arrives. The assistant text is
  markdown, so partial syntax is repaired while it streams.
- Set `status` on `ChatData` to `submitted` after a send and before the first
  token, then `streaming`, then `ready` or `error`. `submitted` shows the
  "Thinking" line until text arrives, and `streaming` shows the stop control.
- For a reasoning block, set `ReasoningData.streaming`. It opens while streaming
  and closes after, unless the reader has already toggled it.
- A tool that is still pending when the stream stops is a failure. Set
  `ToolData.streaming` to `false` when the run ends, so the tool shows "Failed to run".

The same pattern works for a single element. For example, a `plan` only needs its
steps and a `streaming` flag.

## B. Session core with AIConversation

The session core is the protocol state machine, compiled to WebAssembly for web
and to UniFFI bindings for native. Events go in with `dispatch` or
`dispatchBatch`. Snapshots come out. `AIConversation` draws the current
snapshot with the element views.

For how dispatch behaves (ordering, duplicate ids, buffered events), read
[dispatch semantics](../../guides/dispatch-semantics.md). For the JavaScript API,
read [js-core](../../api/js-core.md).

### Web

Load the wasm core once, then create a session. `AIConversation` takes the session
as a prop, or as an id resolved through `AiuxSessionProvider`.

```tsx check
import "@beyond-digital/aiux-web/styles.css";
import { AiuxSession, type AiuxCore } from "@beyond-digital/aiux-core";
import { AIConversation } from "@beyond-digital/aiux-web";

export function createChatSession(core: AiuxCore): AiuxSession {
  return AiuxSession.create(core, { sessionId: "s1" });
}

export function Conversation({ session }: { session: AiuxSession }) {
  return (
    <div style={{ height: "100dvh" }}>
      <AIConversation session={session} mode="fullscreen" />
    </div>
  );
}
```

To create the `core` value, call `wasmCore(module)` on the loaded wasm module, as
shown in [js-core](../../api/js-core.md). That step depends on your bundler, so it
is not in the example.

Feed the session from an adapter. The SSE adapter yields batches of events, so
each batch goes to `dispatchBatch`:

```ts
// Host code. The adapter options depend on your endpoint.
import { createSseAdapter } from "@beyond-digital/aiux-adapter-sse";

const adapter = createSseAdapter({
  url: "/api/agent/stream",
  sessionId: "s1",
  target: { runId: "r1", messageId: "m1", partId: "p1" },
});

for await (const batch of adapter) {
  session.dispatchBatch(batch);
}
```

`createAiSdkAdapter` in `@beyond-digital/aiux-adapter-ai-sdk` does the same for
Vercel AI SDK streams. When you need to batch events yourself, `EventBuffer` and
`createEventDriver` coalesce deltas on a timer (16 to 50 ms, 32 ms by default,
with a cap of 64 events or 64 KB per flush).

If you do not want `AIConversation`, draw `toChatData(session.snapshot())` with
your own layout. `toChatData` is exported from `@beyond-digital/aiux-web`.

### SwiftUI

`AIUXSessionStore` wraps a backend that implements the session calls, and
`AIConversation` (in `AIUXSwiftUI`) draws the store. The backend is usually the
UniFFI `AiuxSession`. See [the quickstart](../../getting-started/quickstart.md)
for creating it.

```swift
import SwiftUI
import AIUXSwiftUI

let store = AIUXSessionStore(backend: backend)   // backend wraps AiuxSession

struct ChatScreen: View {
    let store: AIUXSessionStore
    var body: some View {
        AIConversation(store: store, mode: .fullscreen)
    }
}

// From your transport, feed each batch in order:
let report = try store.ingest(eventsJson: batchJSON)
```

`AIConversation` needs the `AIUXSwiftUI` product. The element views do not.

### Compose

`AIConversation(snapshot, ...)` in `aiux.compose` draws a snapshot. Create the
session through the Compose session store described in the
[quickstart](../../getting-started/quickstart.md), then pass its snapshot in and
handle `onAction`.

```kotlin
AIConversation(
    snapshot = snapshot,
    onAction = { action -> handleAction(action) },
)
```

### Expo

The Expo bridge runs the session natively. Create it, then feed events through a
transport. Batches are coalesced for you.

```ts
// Host code. Call once per conversation.
import { createAIUXSession, createAIUXTransport } from "@beyond-digital/aiux-expo";

createAIUXSession({ sessionId: "s1", title: "Release notes" });
const transport = createAIUXTransport("s1");

// For each protocol event from your stream:
transport.push(event);
```

`AIConversation` from `@beyond-digital/aiux-expo` draws the session. Its
`onAction` handler receives the same actions as the element views (see
[events and actions](events-and-actions.md)).

## Choosing between them

- Use **A** for a single element or a simple chat that you already store.
- Use **B** when the screen must survive a restart (`serialize` and `restore`),
  when several surfaces show one session, or when you need the core to enforce
  the tool and approval lifecycle.
- Do not mix them on one screen. A `ChatData` you build yourself and an
  `AIConversation` drawing a session will disagree about the messages.

## Checklist for streams

- Send the user's message before the first token, so the reader sees it.
- Give every event a stable `messageId` and `partId`. Element events echo these.
- Keep the scroll position of a conversation keyed by conversation id. Reset it
  when the conversation changes, not when a delta arrives.
- Handle an error by setting status to `error` and keeping the partial text, then
  show `errorText` with a retry on the message.
