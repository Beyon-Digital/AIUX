# Expo elements

Source: [`bridges/expo/src/elements`](../../bridges/expo/src/elements). Import from
`@beyond-digital/aiux-expo/elements`. On web, the same import resolves to the web
elements (`index.web.ts`), so one codebase renders on native and on web.

> **Status:** the Expo example builds and runs on an iOS simulator and an Android
> emulator. The element views have not been run on physical iOS or Android
> devices. Check your own setup on a simulator or emulator before relying on
> these views. Expo Go cannot load the native module; use a development build.

## Model

Each element is a native view that takes JSON props and reports JSON events. The
view does not render React Native children. This follows
[ADR 0009](../adr/0009-element-libraries.md): one native boundary per element
instance.

- `data` crosses to native as JSON and is compared by reference. Pass a new
  object when something changes.
- Every interaction arrives as `onEvent({ action, payload })`.
- Native shimmer and scroll fade use gradients, and shimmer stops under reduced
  motion.
- Long transcripts should use `AIChat`, not a React Native list of many
  elements. Each native view costs more than a single conversation view.

## Elements

The package exports 21 element components. Each takes `data` for its data model.

| Element | Component | Data type |
| --- | --- | --- |
| chat | `AIChat` | `ChatData` |
| message | `AIMessage` | `MessageData` |
| prompt-input | `AIPromptInput` | `PromptInputData` |
| suggestion | `AISuggestion` | `SuggestionData` |
| reasoning | `AIReasoning` | `ReasoningData` |
| chain-of-thought | `AIChainOfThought` | `ChainOfThoughtData` |
| plan | `AIPlan` | `PlanData` |
| task | `AITask` | `TaskData` |
| queue | `AIQueue` | `QueueData` |
| subagent | `AISubagent` | `SubagentData` |
| tool | `AITool` | `ToolData` |
| terminal | `AITerminal` | `TerminalData` |
| test-results | `AITestResults` | `TestResultsData` |
| stack-trace | `AIStackTrace` | `StackTraceData` |
| confirmation | `AIConfirmation` | `ConfirmationData` |
| checkpoint | `AICheckpoint` | `CheckpointData` |
| context | `AIContext` | `ContextData` |
| inline-citation | `AIInlineCitation` | `InlineCitationData` |
| sources | `AISources` | `SourcesData` |
| file-tree | `AIFileTree` | `FileTreeData` |
| model-selector | `AIModelSelector` | `ModelSelectorData` |

Data types are re-exported from the same entry point:

```ts
import type { ChatData, ElementEvent, ToolData } from "@beyond-digital/aiux-expo/elements";
```

## Props

Every element takes `AIElementProps<T>`:

```ts
interface AIElementProps<T> {
  data: T;
  onEvent?: ((event: ElementEvent) => void) | undefined;
  style?: StyleProp<ViewStyle> | undefined;
  theme?: AIUXThemeInput | string | undefined;
  sizing?: "intrinsic" | "fill" | undefined;
}
```

- `sizing` defaults to `"intrinsic"`, so the element takes the height of its
  content. `AIChat` defaults to `"fill"`: it fills the parent and scrolls its own
  content. Give the parent a height or `flex: 1`.
- `theme` takes a preset name (for example `"dark"`) or a partial
  `AIUXThemeInput`. Only colours and the colour scheme apply to element views.

## Conversation

`AIChat` renders the conversation and composer. Give it a `key` per
conversation so scroll position and the draft do not carry over.

```tsx
import { View } from "react-native";
import { AIChat } from "@beyond-digital/aiux-expo/elements";
import type { ChatData, ElementEvent } from "@beyond-digital/aiux-expo/elements";

export function Thread({
  conversationId,
  chat,
  send,
}: {
  conversationId: string;
  chat: ChatData;
  send: (text: string) => void;
}) {
  return (
    <View style={{ flex: 1 }}>
      <AIChat
        key={conversationId}
        data={chat}
        theme={{ colorScheme: "system" }}
        onEvent={(event: ElementEvent) => {
          if (event.action === "aiux.composer.send") {
            send(String(event.payload.text ?? ""));
          }
        }}
      />
    </View>
  );
}
```

`aiux.composer.send` carries `text`, `attachmentIds`, and optionally `modelId`
and `effortId`. The composer does nothing else; the host sends the message.

## Reasoning and tools

```tsx
import { AIReasoning, AITool } from "@beyond-digital/aiux-expo/elements";

<AIReasoning data={{ text: "Comparing the two schemas.", streaming: true }} style={{ marginVertical: 8 }} />

<AITool
  data={tool}
  onEvent={(event) => {
    // "aiux.approval.resolve" with approvalId and decision ("approved" or "rejected")
    if (event.action === "aiux.approval.resolve") resolveApproval(event.payload);
  }}
/>
```

`AIReasoning` opens while `streaming` is true and closes afterwards. The
reader's toggle wins once they have toggled it.

## Context and sources

```tsx
import { AIContext, AISources } from "@beyond-digital/aiux-expo/elements";

<AIContext data={{ usedTokens: 12300, maxTokens: 200000 }} />

<AISources
  data={{ sources: [{ id: "s1", url: "https://docs.example.com/limits" }] }}
  onEvent={(event) => {
    if (event.action === "aiux.citation.open") openSource(event.payload);
  }}
/>
```

`aiux.citation.open` carries `sourceId` and `url`. The host opens the link.

## Theme

`AIUXThemeInput` takes the colour roles, spacing, radius, motion, density and a
forced colour scheme:

```tsx
<AIChat
  data={chat}
  theme={{
    colors: { accent: "#7c3aed", userSurface: "#ede9fe" },
    colorScheme: "system",
  }}
/>
```

Unspecified roles fall back to the native defaults. The example app's theme is
in [`examples/expo/src/theme.ts`](../../examples/expo/src/theme.ts).

Changing `colorScheme` after mount may not repaint the native view on iOS. See
the [troubleshooting entry](../troubleshooting.md#expo--react-native).

## Gallery

In `examples/expo`, build the development client and run it:

```sh
pnpm ios        # or: pnpm android
pnpm start
```

In the app, switch on "show element gallery" to render every element with sample
data. The gallery code is in [`examples/expo/src/Gallery.tsx`](../../examples/expo/src/Gallery.tsx).
The native apps have been built and run on a simulator and an emulator, not on
physical devices.

## Peer dependencies

- `expo` `>=57.0.0 <58`
- `react-native` `>=0.86.0 <0.87`
- `react` and `react-dom` `>=19.0.0` (`react-dom` is needed only for web)
- `@beyond-digital/aiux-web` (optional, for the web elements)
