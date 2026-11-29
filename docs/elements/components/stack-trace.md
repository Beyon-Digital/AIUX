# Stack trace

Shows an error as one collapsible row: the error type and message in the title, and the message and frames inside, with a copy action beside the row.

## When to use

Use `stack-trace` when a command, test or tool has failed with an error that carries a stack of frames, or with a message and no frames.

| Need | Use |
| --- | --- |
| An error with its message and frames | `stack-trace` |
| Output of a command, including its error text | `terminal` |
| Failed tests grouped by file | `test-results` |
| A failed tool call with its input and output | `tool` |

The element shows what the host sends. It does not read files. A frame's file reference is a button that emits an event, and the host opens the file.

## Quick start

A press on a frame's file reference emits `aiux.stacktrace.openFrame`. The host opens the file at the line and column.

### Web

```tsx check
import type { StackTraceData } from "@beyond-digital/aiux-protocol-types/elements";
import { StackTraceView } from "@beyond-digital/aiux-web/elements";

declare function openSource(file: string, line?: number, column?: number): void;

const orderError: StackTraceData = {
  errorType: "TypeError",
  message: "Cannot read properties of undefined (reading 'id')",
  frames: [
    { functionName: "loadOrder", file: "src/orders/service.ts", line: 88, column: 21 },
    { functionName: "handleRequest", file: "src/api/routes.ts", line: 40, column: 9 },
    {
      functionName: "processTicksAndRejections",
      file: "node:internal/process/task_queues",
      line: 95,
      internal: true,
    },
  ],
  raw:
    "TypeError: Cannot read properties of undefined (reading 'id')\n" +
    "    at loadOrder (src/orders/service.ts:88:21)\n" +
    "    at handleRequest (src/api/routes.ts:40:9)",
};

export function OrderError({ data = orderError }: { data?: StackTraceData }) {
  return (
    <StackTraceView
      data={data}
      onEvent={(event) => {
        if (event.action !== "aiux.stacktrace.openFrame") return;
        const line = typeof event.payload.line === "number" ? event.payload.line : undefined;
        const column = typeof event.payload.column === "number" ? event.payload.column : undefined;
        openSource(String(event.payload.file ?? ""), line, column);
      }}
    />
  );
}
```

### SwiftUI

```swift check
import SwiftUI
import AIUXElements

struct OrderError: View {
    static let sample = AIEStackTraceData(
        errorType: "TypeError",
        message: "Cannot read properties of undefined (reading 'id')",
        frames: [
            AIEStackFrameData(functionName: "loadOrder", file: "src/orders/service.ts", line: 88, column: 21),
            AIEStackFrameData(functionName: "handleRequest", file: "src/api/routes.ts", line: 40, column: 9),
            AIEStackFrameData(
                functionName: "processTicksAndRejections",
                file: "node:internal/process/task_queues",
                line: 95,
                isInternal: true
            ),
        ]
    )

    let data: AIEStackTraceData
    let onOpenFrame: (String, Int?) -> Void

    var body: some View {
        AIEStackTraceView(data: data) { event in
            guard event.action == "aiux.stacktrace.openFrame",
                  case .string(let file)? = event.payload["file"]
            else { return }
            var line: Int?
            if case .number(let value)? = event.payload["line"] {
                line = Int(value)
            }
            onOpenFrame(file, line)
        }
    }
}
```

### Compose

```kotlin check
import aiux.elements.elements.AIEStackTraceView
import aiux.elements.model.AIEStackFrameData
import aiux.elements.model.AIEStackTraceData
import androidx.compose.runtime.Composable
import kotlinx.serialization.json.jsonPrimitive

private val orderError = AIEStackTraceData(
    errorType = "TypeError",
    message = "Cannot read properties of undefined (reading 'id')",
    frames = listOf(
        AIEStackFrameData(functionName = "loadOrder", file = "src/orders/service.ts", line = 88, column = 21),
        AIEStackFrameData(functionName = "handleRequest", file = "src/api/routes.ts", line = 40, column = 9),
        AIEStackFrameData(
            functionName = "processTicksAndRejections",
            file = "node:internal/process/task_queues",
            line = 95,
            internal = true,
        ),
    ),
)

@Composable
fun OrderError(onOpenFrame: (String) -> Unit) {
    AIEStackTraceView(
        data = orderError,
        onEvent = { event ->
            if (event.action == "aiux.stacktrace.openFrame") {
                event.payload["file"]?.jsonPrimitive?.content?.let(onOpenFrame)
            }
        },
    )
}
```

### Expo

```tsx check
import { AIStackTrace } from "@beyond-digital/aiux-expo/elements";
import type { StackTraceData } from "@beyond-digital/aiux-expo/elements";

declare function openSource(file: string): void;

const timeout: StackTraceData = {
  message: "Request timed out after 30 seconds",
  frames: [],
};

export function TimeoutError() {
  return (
    <AIStackTrace
      data={timeout}
      onEvent={(event) => {
        if (event.action === "aiux.stacktrace.openFrame") openSource(String(event.payload.file ?? ""));
      }}
    />
  );
}
```

## Composing with slot components

Web and Compose expose the parts: the header with the copy action, the message, and the frame list. SwiftUI and Expo offer only the data view.

Web:

```tsx check
import type { ElementEvent, StackTraceData } from "@beyond-digital/aiux-protocol-types/elements";
import {
  StackTrace,
  StackTraceContent,
  StackTraceFrames,
  StackTraceHeader,
  StackTraceMessage,
  formatStackTrace,
} from "@beyond-digital/aiux-web/elements";

export function ParserFailure({
  data,
  onEvent,
}: {
  data: StackTraceData;
  onEvent: (event: ElementEvent) => void;
}) {
  return (
    <StackTrace>
      <StackTraceHeader title={`Failed: ${data.errorType ?? "Error"}`} copyText={formatStackTrace(data)} />
      <StackTraceContent>
        <StackTraceMessage data={data} />
        <StackTraceFrames frames={data.frames} onEvent={onEvent} />
      </StackTraceContent>
    </StackTrace>
  );
}
```

Compose:

```kotlin check
import aiux.elements.elements.AIEStackFrames
import aiux.elements.elements.AIEStackTrace
import aiux.elements.elements.AIEStackTraceMessage
import aiux.elements.elements.aieFormatStackTrace
import aiux.elements.model.AIEStackFrameData
import aiux.elements.model.AIEStackTraceData
import androidx.compose.runtime.Composable

@Composable
fun ParserFailure(data: AIEStackTraceData, onOpenFrame: (AIEStackFrameData) -> Unit) {
    AIEStackTrace(
        title = "Failed: ${data.errorType ?: "Error"}",
        copyText = aieFormatStackTrace(data),
    ) {
        AIEStackTraceMessage(text = data.message)
        AIEStackFrames(frames = data.frames, onOpenFrame = onOpenFrame)
    }
}
```

## Open and closed defaults

- The row is closed by default, so the reader sees the title first.
- Setting `defaultOpen: true` in the data opens it on first render. Web's `autoOpen` on `StackTrace` does the same for the composed form.
- Once the reader opens or closes the row, that choice wins.
- Opening takes 200 ms and closing takes 160 ms, both ease-out, with the height and content opacity animating together. Reduced motion makes changes instant.

## States

| State | Data | What the reader sees |
| --- | --- | --- |
| Typed error with frames | `errorType` and `frames` | "Failed: TypeError: <message>" in the error colour and icon. |
| No type | `errorType` absent | "Failed: <message>". |
| No frames | `frames: []` | The message only. No frame list. |
| Internal frame | `internal: true` | The frame is dimmed. It keeps its text. |
| Frame with no file | `file` absent | The frame is shown as text, with no button. |
| Frame with a file | `file` set | The file and line are a button. |
| Raw text present | `raw` set | Copy puts the raw text on the clipboard. |
| No raw text | `raw` absent | Copy puts a plain formatted trace on the clipboard, one "at" line per frame. |

## Events

| Action | Payload | What the host should do |
| --- | --- | --- |
| `aiux.stacktrace.openFrame` | `file`, `line?`, `column?`, `messageId?`, `partId?` | Open `file` in the editor at `line` and `column`. The path may be relative to the project, so resolve it before opening. |

Copy is handled by the element and emits no event.

## Behaviour and accessibility

- The message is shown in full, not truncated. Long messages wrap.
- The frame list is monospace on a muted surface. Frames stay in their order.
- The title and the icon show the error, so the state does not depend on colour.
- A frame's location is a real button only when it has a file. Its text is the location, such as `src/api/routes.ts:40:9`.
- Touch targets are at least 44 pt on Apple platforms and 48 dp on Android.

Reference: [Stack trace API](../reference/stack-trace.md).
