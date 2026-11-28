# Terminal

Shows a shell command and its output as one collapsible row, with the title giving the command's status and exit code.

## When to use

Use `terminal` when the agent runs a shell command and the reader may want to see its output. The output can be long and can stream in while the command runs.

| Need | Use |
| --- | --- |
| A shell command and its output | `terminal` |
| A failed test run, by file and by test | `test-results` |
| An error with its stack frames | `stack-trace` |
| A tool call with input and output as code blocks | `tool` |

Output keeps its ANSI colour codes. The element draws the colours and does not run anything.

## Quick start

A clear press emits `aiux.terminal.clear`. The host decides whether to clear the output, and sends the data again.

### Web

```tsx check
import type { TerminalData } from "@beyond-digital/aiux-protocol-types/elements";
import { TerminalView } from "@beyond-digital/aiux-web/elements";

declare function clearOutput(): void;

const failedTest: TerminalData = {
  command: "pnpm test",
  output:
    "\u001b[31mFAIL\u001b[0m src/parser.test.ts\n  x parses nested arrays\n    Expected 3 received 2\n\nTest Files  1 failed | 11 passed (12)",
  status: "error",
  exitCode: 1,
};

export function CommandOutput({ data = failedTest }: { data?: TerminalData }) {
  return (
    <TerminalView
      data={data}
      onEvent={(event) => {
        if (event.action === "aiux.terminal.clear") clearOutput();
      }}
    />
  );
}
```

### SwiftUI

```swift check
import SwiftUI
import AIUXElements

struct CommandOutput: View {
    static let sample = AIETerminalData(
        command: "git status --short",
        output: "\u{1B}[32mM\u{1B}[0m  src/app.ts\n\u{1B}[32mM\u{1B}[0m  src/lib/format-date.ts\n\u{1B}[31m??\u{1B}[0m notes.txt\n",
        status: .done,
        exitCode: 0
    )

    let data: AIETerminalData
    let onClear: () -> Void

    var body: some View {
        AIETerminalView(data: data) { event in
            if event.action == "aiux.terminal.clear" { onClear() }
        }
    }
}
```

### Compose

```kotlin check
import aiux.elements.elements.AIETerminalView
import aiux.elements.model.AIETerminalData
import aiux.elements.model.AIETerminalStatus
import androidx.compose.runtime.Composable

private val sampleCommand = AIETerminalData(
    command = "git status --short",
    output = "\u001b[32mM\u001b[0m  src/app.ts\n\u001b[32mM\u001b[0m  src/lib/format-date.ts\n\u001b[31m??\u001b[0m notes.txt\n",
    status = AIETerminalStatus.DONE,
    exitCode = 0,
)

@Composable
fun CommandOutput(data: AIETerminalData = sampleCommand, onClear: () -> Unit) {
    AIETerminalView(
        data = data,
        onEvent = { event ->
            if (event.action == "aiux.terminal.clear") onClear()
        },
    )
}
```

### Expo

```tsx check
import { AITerminal } from "@beyond-digital/aiux-expo/elements";
import type { TerminalData } from "@beyond-digital/aiux-expo/elements";

declare function clearOutput(): void;

const build: TerminalData = {
  command: "npm run build",
  output: "> web@1.4.0 build\n> vite build\n\nvite v5.4.2 building for production...",
  status: "running",
};

export function BuildOutput() {
  return (
    <AITerminal
      data={build}
      onEvent={(event) => {
        if (event.action === "aiux.terminal.clear") clearOutput();
      }}
    />
  );
}
```

## Composing with slot components

Web and Compose expose the parts. The header holds the trigger and any buttons placed beside it, the content holds the output. SwiftUI and Expo offer only the data view.

Web:

```tsx check
import { Terminal, TerminalContent, TerminalHeader, TerminalOutput } from "@beyond-digital/aiux-web/elements";

export function GitStatus() {
  const output = "\u001b[32mM\u001b[0m  src/app.ts\n\u001b[31m??\u001b[0m notes.txt\n";

  return (
    <Terminal autoOpen>
      <TerminalHeader title="Ran git status --short" />
      <TerminalContent>
        <TerminalOutput output={output} status="done" />
      </TerminalContent>
    </Terminal>
  );
}
```

Compose puts a copy action and a clear action beside the trigger when they are given:

```kotlin check
import aiux.elements.elements.AIETerminal
import aiux.elements.elements.AIETerminalOutput
import androidx.compose.runtime.Composable

@Composable
fun GitStatus(output: String, onClear: () -> Unit) {
    AIETerminal(
        title = "Ran git status --short",
        copyText = { output },
        onClear = onClear,
    ) {
        AIETerminalOutput(output = output, running = false)
    }
}
```

## Streaming updates

A running command streams its output. The host sends a new `data` object each time output arrives, with the new text appended. The output follows the end while the status is `running`, and the reader can scroll up to read earlier lines.

```tsx check
import type { TerminalData } from "@beyond-digital/aiux-protocol-types/elements";
import { TerminalView } from "@beyond-digital/aiux-web/elements";

export function appendChunk(data: TerminalData, chunk: string, exitCode?: number): TerminalData {
  const finished = exitCode !== undefined;
  return {
    ...data,
    output: data.output + chunk,
    status: finished ? "done" : "running",
    ...(finished ? { exitCode } : {}),
  };
}

export function LiveTerminal({ data }: { data: TerminalData }) {
  return <TerminalView data={data} />;
}
```

When the command finishes, send `status: "done"` with its `exitCode`. A non-zero exit code makes the row an error even if `status` is `done`.

On SwiftUI, a running command is the same view with `status: .running`:

```swift check
import SwiftUI
import AIUXElements

struct LiveTerminal: View {
    let command: String
    let output: String
    let finished: Bool
    let exitCode: Int?
    let onClear: () -> Void

    var body: some View {
        AIETerminalView(
            data: AIETerminalData(
                command: command,
                output: output,
                status: finished ? .done : .running,
                exitCode: exitCode
            )
        ) { event in
            if event.action == "aiux.terminal.clear" { onClear() }
        }
    }
}
```

Compose uses the same fields on `AIETerminalData`. Pass `status = AIETerminalStatus.RUNNING` until the command ends.

## Open and closed defaults

- The row is closed until output first arrives. When output arrives it opens once.
- After that, the reader's choice wins. Closing it keeps it closed while new output arrives.
- Setting `defaultOpen: true` in the data opens the row from the start. Use it for a result the reader should see at once, such as a failed command. Web's `autoOpen` on `Terminal` does the same for the composed form.
- Opening takes 200 ms and closing takes 160 ms, both ease-out, with the height and the content opacity animating together. Reduced motion makes changes instant.

## States

| State | Data | What the reader sees |
| --- | --- | --- |
| Running | `status: "running"` | "Running <command>" with a shimmering title. Output streams in. |
| Done, exit 0 | `status: "done"`, `exitCode: 0` | "Ran <command>" as a plain row. |
| Non-zero exit | `exitCode: 1` | "<command> exited with code 1" in the error colour and icon. |
| Error with no exit code | `status: "error"` | "<command> failed" in the error colour and icon. |
| No command | `command` absent | The title reads "Ran command" or "Running command". |
| No output yet | `output: ""` | The row is closed. Copy is disabled. |
| Long output | many lines | The output scrolls inside a block about 256 px or dp high, and wraps. Compose and SwiftUI keep only the last 2,000 lines. |

## Events

| Action | Payload | What the host should do |
| --- | --- | --- |
| `aiux.terminal.clear` | `messageId?`, `partId?` | The reader pressed Clear. Empty the output, or send the data without it. The element does not clear its own output. |

Copy is handled by the element and emits no event.

## Behaviour and accessibility

- Web removes the colour codes from copied text. The copied text is plain.
- Colour is one part of the output, not of the state. The title and icon show whether the command is running, succeeded or failed.
- On web the output region is labelled "Output", the copy button is labelled "Copy output" and the clear button is labelled "Clear output".
- Touch targets are at least 44 pt on Apple platforms and 48 dp on Android.

Reference: [Terminal API](../reference/terminal.md).
