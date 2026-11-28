# Security

The element libraries display content from models, tools, files and remote
sources. This guide says how each piece is handled, what the host must check,
and which gaps are still open. The open items are also listed in
[`TASKS.md`](../../../TASKS.md) under the AI Elements section.

## Trust model

- Everything the agent, a tool, a file or a remote source produces is data. The
  elements display it. They do not run it.
- The host decides every action. Elements do not send messages, open files, run
  commands or follow links on native platforms. They emit an event, and your
  handler acts.
- An approval is the only gate the element UI offers before a tool runs. Your
  side must enforce it (see [approvals](#approvals)).

## Literal text

Text from the user, system and tool roles is shown as written, not as markdown.
Assistant text is markdown. This applies on every platform, so a user typing
`**bold**` sees the asterisks.

Tool input and output are shown in code blocks, wrapped, with a maximum height.
Raw JSON is not shown until the reader expands the block. An error is shown as
text with its reason, not only in red.

Terminal output is text. ANSI colour codes are drawn as colour. Other control
sequences are not executed.

## Markdown

- **Web.** Markdown is sanitised before it renders. A link or image whose
  address is blocked reads as plain text. Partial syntax while streaming never
  shows raw markers.
- **SwiftUI and Compose.** Markdown is parsed into native text. Only http, https,
  mailto and `aiux-cite` links are tappable, and a tap is handed to your handler.

### Images in markdown

Remote images in markdown are never loaded. On every platform the element shows
the alt text, or the word "Image", as a link. Tapping it emits
`aiux.link.open` with the image's address. Web renders no `img` element for
markdown images.

## Links and URLs

| Surface | Web | SwiftUI and Compose |
| --- | --- | --- |
| Markdown links | Safe addresses become anchors that open in a new tab with `noopener noreferrer`. The event is also emitted. Unsafe addresses such as `javascript:`, `data:` and `vbscript:` are dropped | Only http, https, mailto and `aiux-cite` are tappable. The element never opens the URL; your handler does |
| Citations and sources | Only http and https become links | Your handler opens the URL |
| `aiux:` addresses | Accepted. These are host-mediated references, not web addresses | Treat as internal. Resolve them yourself or ignore them |
| Attachment and avatar images | Loaded from http, https, `aiux:`, `data:image/` and relative sources | SwiftUI loads any URL you pass (see [known gaps](#known-gaps)). Compose: the avatar is a composable you supply |

The web link is a real anchor. The browser opens it when the reader clicks, and
the `aiux.link.open` event is informational. If you need to stop the navigation,
do not render untrusted markdown with the web elements, or intercept the click in
your own renderer.

### What your handler must check

- **Before you open a URL** from `aiux.link.open` or `aiux.citation.open`, check
  it is a web address you expect. Show the destination to the reader if the link
  came from the model.
- **File paths** from `aiux.file.select` and `aiux.stacktrace.openFrame` come from
  the agent. Accept only relative paths inside the workspace, with no `..`
  segments. Reject anything else.
- **Attachment addresses** come from the agent too. Load them only through your
  own proxy or from a host you trust.

## Approvals

A tool that needs approval appears as an approval with three parts, in this order:

1. The tool name, shown as "Tool: <name>".
2. The description the agent supplied.
3. The input, in a code block, above the Deny and Approve buttons.

The input is what will run. Read it before you approve. The element views
(`tool` in approval state, and `confirmation`) show the input. The legacy web
`AIApproval` view does not (see [known gaps](#known-gaps)), so use the element
views for tool approvals.

Your handler must:

- Accept one decision per `approvalId`. The buttons disable after one press, but
  do not rely on that.
- Check that the `approvalId` belongs to the pending call you issued. Reject an
  unknown or stale id.
- Never approve because the message text says so. Only the reader's decision on
  the element counts.
- Show "Expired" for an approval that timed out (`resolvedLabel: "Expired"`),
  so the reader does not think it ran.

## Stack traces and files

A stack trace shows its frames with file references as buttons. Pressing one emits
`aiux.stacktrace.openFrame` with `file`, `line` and `column`. The element does not
open the file. Your editor integration does, after the path checks above.

The file tree shows paths as flat strings from the agent. The element builds the
folders from them. Selecting a file emits `aiux.file.select` with the path. It
does not read the file.

## Known gaps

These are open in [`TASKS.md`](../../../TASKS.md) and are not fixed in this release.

- **Images load automatically in some places.** Attachment, avatar and surface
  images still load without a tap. Native attachment and avatar images use
  `AsyncImage`. On web, attachment images load from the allowed sources above.
  Pass only trusted addresses for these fields, or proxy them through your own
  host.
- **Legacy approvals omit input.** The web `AIApproval` view does not show the
  tool input. Use `ToolView` or `ConfirmationView` for approvals.
- **Native behaviour is not verified on devices.** Physical iOS and Android
  devices, and the Expo native builds, have not been run. Treat security claims
  about native views as tested on simulators and emulators only.

## Data in events

Events carry the content they describe: a message's text, a prompt, a path. Your
handler receives it in full. Do not write full payloads to shared logs in
production, and do not put secrets into element data.
