# Web elements

Source: [`renderers/web/src/elements`](../../renderers/web/src/elements). Import from
`@beyond-digital/aiux-web/elements` and load the stylesheet once:

```ts
import "@beyond-digital/aiux-web/styles.css";
import { ChatView, PromptInputView } from "@beyond-digital/aiux-web/elements";
```

Data types come from `@beyond-digital/aiux-protocol-types/elements`. Every data
view has the same props, `ElementViewProps<T>`:

```ts
{ data: T; onEvent?: (e: ElementEvent) => void; className?: string }
```

## Data views

Each element has a `<Name>View` that renders the whole data model.

| Element | View | Data type | Extra props |
| --- | --- | --- | --- |
| chat | `ChatView` | `ChatData` | `onFiles` |
| message | `MessageView` | `MessageData` | `sources` |
| prompt-input | `PromptInputView` | `PromptInputData` | `onFiles` |
| suggestion | `SuggestionView` | `SuggestionData` | |
| reasoning | `ReasoningView` | `ReasoningData` | |
| chain-of-thought | `ChainOfThoughtView` | `ChainOfThoughtData` | |
| plan | `PlanView` | `PlanData` | |
| task | `TaskView` | `TaskData` | |
| queue | `QueueView` | `QueueData` | |
| subagent | `SubagentView` | `SubagentData` | |
| tool | `ToolView` | `ToolData` | |
| terminal | `TerminalView` | `TerminalData` | |
| test-results | `TestResultsView` | `TestResultsData` | |
| stack-trace | `StackTraceView` | `StackTraceData` | |
| confirmation | `ConfirmationView` | `ConfirmationData` | |
| checkpoint | `CheckpointView` | `CheckpointData` | |
| context | `ContextView` | `ContextData` | |
| inline-citation | `InlineCitationView` | `InlineCitationData` | |
| sources | `SourcesView` | `SourcesData` | |
| file-tree | `FileTreeView` | `FileTreeData` | |
| model-selector | `ModelSelectorView` | `ModelSelectorData` | |

## Conversation

`ChatView` lays out messages, suggestions and the composer. Its parent must
have a height, because the conversation scrolls inside it.

```tsx
import type { ChatData, ElementEvent } from "@beyond-digital/aiux-protocol-types/elements";
import { ChatView } from "@beyond-digital/aiux-web/elements";

export function Conversation({ chat }: { chat: ChatData }) {
  function onEvent(event: ElementEvent) {
    switch (event.action) {
      case "aiux.composer.send":
        void sendToBackend(String(event.payload.text ?? ""));
        break;
      case "aiux.composer.cancel":
        cancelRun();
        break;
    }
  }

  return (
    <div style={{ height: "100dvh" }}>
      <ChatView data={chat} onEvent={onEvent} onFiles={(files) => attach(files)} />
    </div>
  );
}

// sendToBackend, cancelRun and attach are the host's own functions.
```

Use `PromptInputView` on its own for a composer without a transcript:

```tsx
<PromptInputView
  data={{ placeholder: "Ask a question", status: "ready" }}
  onEvent={(e) => {
    if (e.action === "aiux.composer.send") void sendToBackend(String(e.payload.text ?? ""));
  }}
/>
```

## Messages and suggestions

```tsx
import { MessageView, SuggestionView } from "@beyond-digital/aiux-web/elements";

<MessageView
  data={{ id: "m1", role: "assistant", text: "Summary **ready**.", actions: ["copy", "good", "bad"] }}
  sources={[{ id: "s1", url: "https://example.com/report", title: "Report" }]}
  onEvent={(e) => {
    if (e.action === "aiux.message.feedback") saveFeedback(e.payload);
  }}
/>

<SuggestionView
  data={{ suggestions: [{ id: "q1", label: "Explain the diff", prompt: "Explain the diff." }] }}
  onEvent={(e) => {
    if (e.action === "aiux.suggestion.select") void sendToBackend(String(e.payload.prompt ?? ""));
  }}
/>
```

`MessageView` also emits `aiux.message.copy`, `aiux.message.retry`,
`aiux.message.edit` and `aiux.error.retry`. Citations in the text written as
`aiux-cite:<id>` resolve against `sources`.

## Reasoning and process

```tsx
import { PlanView, ReasoningView } from "@beyond-digital/aiux-web/elements";

<ReasoningView data={{ text: "Comparing the two schemas.", streaming: true }} />

<PlanView
  data={{
    title: "Migrate the API",
    description: "Three steps",
    streaming: true,
    steps: [
      { id: "1", title: "Read the old schema", status: "complete" },
      { id: "2", title: "Write the new handlers", status: "running" },
      { id: "3", title: "Remove the old routes", status: "pending" },
    ],
  }}
/>
```

The `ChainOfThought`, `Task`, `Queue` and `Subagent` views follow the same
pattern. Their data types are in the protocol types package.

## Tools, terminal and results

```tsx
import { TerminalView, TestResultsView, ToolView } from "@beyond-digital/aiux-web/elements";

<ToolView
  data={{
    id: "t1",
    name: "search",
    state: "approval-requested",
    input: { query: "release notes" },
    approval: { id: "ap-1", title: "Run search?" },
  }}
  onEvent={(e) => {
    // e.action === "aiux.approval.resolve"; payload { approvalId, decision }
    if (e.action === "aiux.approval.resolve") resolveApproval(e.payload);
  }}
/>

<TerminalView
  data={{ command: "pnpm test", output: "\u001b[32mPASS\u001b[0m 12 tests", status: "done", exitCode: 0 }}
  onEvent={(e) => {
    if (e.action === "aiux.terminal.clear") clearOutput();
  }}
/>
```

`ConfirmationView` and `ToolView` (approval state) emit
`aiux.approval.resolve` with `{ approvalId, decision }`, where `decision` is
`"approved"` or `"rejected"`. The approval buttons disable after one press.

## Context and sources

```tsx
import { ContextView, InlineCitationView, SourcesView } from "@beyond-digital/aiux-web/elements";

<ContextView data={{ usedTokens: 12300, maxTokens: 200000, inputTokens: 9800, outputTokens: 2500 }} />

<InlineCitationView
  data={{
    text: "Rate limits reset hourly.",
    sources: [{ id: "s1", url: "https://docs.example.com/limits", quote: "resets hourly" }],
  }}
  onEvent={(e) => {
    if (e.action === "aiux.citation.open") openSource(e.payload);
  }}
/>

<SourcesView
  data={{ sources: [{ id: "s1", url: "https://docs.example.com/limits" }] }}
  onEvent={(e) => {
    if (e.action === "aiux.citation.open") openSource(e.payload);
  }}
/>
```

`aiux.citation.open` is emitted with `{ sourceId, url }`. Hosts open the link
themselves; the element does not navigate.

## Composable parts

For custom layouts, the parts behind each view are exported. These are the
ones most hosts use:

- Conversation: `Chat`, `ChatConversation`, `ChatItem`, `ChatEmpty`,
  `ChatThinking`, `ChatMessage`, `ChatFooter`
- Composer: `PromptInput`, `PromptInputTextarea`, `PromptInputSubmit`,
  `PromptInputAttachments`, `PromptInputAttachButton`, `PromptInputFooter`
- Reasoning: `Reasoning`, `ReasoningTrigger`, `ReasoningContent`
- Plan: `Plan`, `PlanHeader`, `PlanDescription`, `PlanContent`, `PlanStep`
- Tool: `Tool`, `ToolHeader`, `ToolContent`, `ToolInput`, `ToolOutput`, `ToolApproval`
- Message: `Message`, `MessageHeader`, `MessageContent`, `MessageResponse`,
  `MessageActions`, `MessageAction`, `MessageCopyAction`, `MessageError`,
  `MessageAttachments`
- Markdown: `Response`

```tsx
import { Reasoning, ReasoningContent, ReasoningTrigger, Response } from "@beyond-digital/aiux-web/elements";

<Reasoning streaming={isStreaming} durationMs={4200}>
  <ReasoningTrigger />
  <ReasoningContent>
    <Response>{reasoningText}</Response>
  </ReasoningContent>
</Reasoning>
```

`Reasoning` takes `streaming`, `durationMs`, `collapsible` and `autoOpen`.
The reader's toggle wins once they have opened or closed it.

## Styling

- Import `@beyond-digital/aiux-web/styles.css` once. It includes the tokens,
  the element styles and the legacy styles.
- Element roots carry an `aie` class and a `data-slot` attribute, for example
  `data-slot="chat"` or `data-slot="prompt-input"`. Target those attributes in
  your own CSS rather than internal class names.
- Colours come from the custom properties in `tokens.css`. Override them
  (see [Theme with design tokens](README.md#theme-with-design-tokens)).
- Reduced motion follows `prefers-reduced-motion`.

## Relationship to the session-driven conversation

`AIConversation` and the other legacy components (`AIMessage`, `AIComposer`,
`AIApproval`, and so on) emit the same action ids and style with the legacy
`aiux-*` classes. New code should use the element views above. See
[migration to 0.3](migration-0.3.md).
