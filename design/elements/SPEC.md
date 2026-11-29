# Element specification

One spec for web, SwiftUI and Compose. Data shapes: `adapters/shared/src/elements.ts`.
Actions: `design/actions.json`. Colours, spacing, type, motion: generated tokens only.

## Rules for every element

- Three layers: data model, composable slot components, data view `(data, onEvent)`.
- Naming: web `Reasoning`, `ReasoningTrigger`, `ReasoningContent`, `ReasoningView`. Swift `AIEReasoning`, `AIEReasoningView(data:onEvent:)`. Kotlin `AIEReasoning(...)`, `AIEReasoningView(data, onEvent, modifier)`.
- Elements are stateless about the session. Local state only for open/closed, copied, draft text.
- Open state: `open = userChoice ?? automatic`. Once the reader toggles, their choice wins.
- Sentence case. No emoji. Lucide icons. Touch targets 44 pt / 48 dp. Never colour alone for state.
- Icon-only buttons have an accessibility label. Decorative icons are hidden.
- 120-200 ms, ease-out. Animate opacity and transform; collapsibles are the one exception and also animate height (see Collapsible motion). Honour reduced motion.
- No hard-coded colours or off-scale sizes.

- Chat adds `messageId` and `partId` to the payload of every event raised by a message part, so hosts can identify the target.
- A stopped or failed reply keeps nothing spinning: in a cancelled or failed message, reasoning is no longer streaming, a pending tool call is no longer streaming, running steps and tasks show as pending, a running terminal shows as failed and running tests show as skipped.
- Remote images in markdown are never loaded automatically: show the alt text as a link. Text from tool, system and user roles is literal, not markdown.

## Primitives

**Trace** (most elements use it). Column, gap 8. `TraceLine(status, icon, title, description)`: text sm, muted foreground, icon 16, gap 8, title truncates to one line, description muted (full strength, for contrast) with tabular digits and never truncates.
Status: none = done; `running` = title shimmers; `error` = destructive colour; `pending` = 60% opacity.
`TraceCollapsible`: default closed; trigger is the line plus a 16 chevron that rotates 90 degrees when open; reads as a button with expanded state. Opens and closes with the Collapsible motion. Content: top gap 8, bottom 4, left inset 7, 1 px left border, padding-left 16, muted text. `keepMounted` keeps nested open state.

**Collapsible motion** (default for every collapsible, trace row group, file-tree folder, test suite and element built on them):
- Open: height from 0 to content height with content opacity 0 to 1, `motion.collapseOpen` (200 ms), ease-out.
- Close: the reverse over `motion.collapseClose` (160 ms). Content stays clipped while moving; it is not interactive or read by screen readers once closing.
- The chevron rotates with the same duration and easing.
- Content that is open on first render appears without animation. Only open and close animate: content that grows while open (streaming) resizes immediately.
- Automatic open and close (for example reasoning finishing) animate the same way as a reader's press.
- Reduced motion (system setting) or motion turned off: instant, no height animation, no fade.
- Apps can turn it off: web sets `--aie-collapse-open` and `--aie-collapse-close` to `0ms`; SwiftUI `.aieMotion(.none)`; Compose `AIETheme(motion = AIEMotionSettings.None)`. Both native settings also accept custom durations: `AIEMotionSettings(collapseOpen:, collapseClose:)` (seconds in Swift, milliseconds in Kotlin).

**Shimmer**: highlight sweeping across text, 2000 ms, loops, reading direction, off under reduced motion.
**Scroll fade**: edge fade of 12% capped at 40 px, only on edges with more content.
**Button**: heights 40 / 32 / 24; variants default, outline, secondary, ghost, destructive, link; sizes default, sm, xs, icon, iconSm, iconXs; radius md; text sm medium; disabled 50% opacity; spinner replaces leading icon while loading.
**Badge**: secondary and outline; text xs medium; radius full; padding 8 x 2.
**Spinner**: rotating loader-circle, 16.
**Progress**: 8 high, radius full, primary fill on muted track, accessible value.
**Item**: outline row, radius lg, 1 px border, padding 12; media, title (sm medium), description (sm muted), trailing actions that wrap below on narrow widths.
**Marker**: variants default (inline note), border (bottom rule), separator (centred label between rules). Text sm muted, icon 16, optional shimmer when running.
**Bubble**: variants default (primary), secondary, muted, tinted, outline, ghost (no padding, full width), destructive (destructive 10% background). Radius xl, padding 12 x 8, text sm, max width 80% (not ghost), align start or end. Reactions: small muted pill overlapping an edge, side top/bottom, align start/end.
**Message**: row, gap 8; `align=end` mirrors. Avatar 32 circle at the bottom. Content column gap 10. Header and footer: xs medium muted, padding-x 12; footer follows alignment.
**Attachment**: states idle, uploading, processing, error, done; sizes default, sm, xs; horizontal or vertical; media (icon or image), title, description, actions. Uploading/processing shimmer the title; error uses destructive and shows the reason as text. Group scrolls sideways with edge fade.
**Code block**: border, radius lg; optional header with title and actions; copy button shows a check for 2 s and announces "Copied"; monospace sm (size sm = xs); optional line numbers (hidden from screen readers), wrap, added/removed lines marked with +/- and tint, destructive variant; horizontal scroll when not wrapping; syntax colours from `syntax-*` tokens.
**Markdown**: headings, paragraphs, bold, italic, strike, inline code, links (emit `aiux.link.open`), ordered/unordered/task lists, quotes, rules, tables (scroll sideways), fenced code via Code block. Incomplete syntax while streaming must not flash raw markers. Links `aiux-cite:<id>` render inline citations.
**Message scroller**: `autoScroll` follows new content only while the reader is within 8 of the end; touch, wheel, keyboard or jump releases it; returning to the end or pressing the button resumes. A new anchor row (the user's message) settles near the top leaving a 64 peek of the previous row. Initial position start, end or last-anchor, applied before first paint. Prepending history keeps the visible row still. Round outline button, bottom centre, appears when not at end, label "Scroll to end", 200 ms fade and scale. Gap 24 between rows.
**Input group**: bordered container radius lg; auto-growing text area; addons at block-start (attachments) and block-end (buttons); focus ring on the container.
**Composer glass (iOS 26 and later, SwiftUI only)**: owner-approved exception to the no-glass rule, for the chat composer only.
- The prompt input in a chat or conversation uses the system Liquid Glass material (`glassEffect`, interactive, rounded rectangle radius 24, continuous), floating 8-12 above the bottom safe area and the keyboard, with the transcript scrolling underneath it.
- No glass on glass: controls inside stay plain; send stays a solid primary button. No custom blur, tint gradients or imitation glass.
- iOS 18-25, and builds with an older Xcode, keep the solid bordered composer. Android and web are unchanged.
- Default is automatic. `.aieComposerStyle(.solid)` turns glass off; `.glass` and `.automatic` use it where available.
- The last message, the scroll-to-end button and follow-at-end must stay clear of the composer. Reduce Transparency and Increase Contrast must stay legible (use system behaviour; verify). The focus indicator stays visible.

## Elements

**chain-of-thought**: TraceCollapsible titled "Researching" (running) or "Researched in N steps". Open while running. Each step is a TraceLine: running shimmer, done circle-check, error circle-x. Detail text and result badges under the step.
**chat**: Message scroller + messages (user: muted bubble aligned end; assistant: ghost, aligned start, markdown) with parts rendered by their elements, suggestions above the input, prompt input pinned at the bottom, column max 720. Empty: one title and one sentence. Streaming with no text yet shows a shimmering "Thinking" line. User message is the scroll anchor.
**checkpoint**: separator Marker with bookmark icon, label and outline xs button "Restore" (tooltip "Restore to this point") -> `aiux.checkpoint.restore`.
**confirmation**: `approval-requested`: Item with terminal icon, title, description, "Deny" (outline sm) and "Approve" (sm) -> `aiux.approval.resolve` decision `rejected`/`approved`; buttons disable after a press. Afterwards a TraceLine titled "<label>: <title>", where label is `resolvedLabel` if set, else approved running "Approved" or denied "Denied" (e.g. "Approved: Write to the migration file?", "Expired: Deploy to production?" with `resolvedLabel: "Expired"`). The title stays on one line, so the prompt is not dropped. Haptic on approve.
**context**: outline sm button "N% context" (N = round(used/max*100), clamped 0-100) opens a popover (web hover card; native tap popover or sheet), width 256: "Context", "used / max" in compact form (12.3K), progress labelled "Context used", rows for input, output, reasoning, cached and cost when present.
**file-tree**: ghost sm rows full width, leading aligned. Folder: chevron rotates 90, folder / folder-open icon, children indented 16, open by default. File: file icon; selected row uses accent background and selected semantics; press -> `aiux.file.select`. Entries are flat paths; build the tree, folders first, then by name; create missing parent folders.
**inline-citation**: sentence text followed by a secondary xs button with the first host name (plus "+N"). Press opens popover/sheet: each source's title (fallback host), URL host, quote as blockquote; opening emits `aiux.citation.open`. Link label includes "opens in a new tab" on web.
**message**: Message + Bubble + markdown; attachments above the bubble; footer actions as ghost iconSm buttons: copy (check for 2 s, emits `aiux.message.copy` and copies), retry, good, bad (toggle, selected state, `aiux.message.feedback`), edit. Native: long press opens the same actions as a context menu. Streaming shows a caret. `errorText`: destructive line with "Retry" -> `aiux.error.retry`.
**model-selector**: ghost sm button with model name and chevron-down opens a menu grouped by provider with a radio check; optional second menu for effort. Emits `aiux.model.select` / `aiux.effort.select`. Native system menus.
**plan**: TraceCollapsible, open by default, route icon, title "Plan: <title>", trigger description "N of M done", line running while `streaming`. Description above steps. Steps: complete circle-check; running circle-dot + running; pending circle + pending; error circle-x + error.
**prompt-input**: Input group. Attachments (block-start) with remove buttons. Text area placeholder "Send a message", grows to 6 lines. Bottom bar: attach (outline iconSm, plus), model selector, spacer, send (default iconSm, arrow-up, disabled when empty and no attachments). `submitted` shows spinner, `streaming` shows square "Stop" -> `aiux.composer.cancel`. Hardware Enter sends, Shift+Enter inserts newline, never during IME composition; software keyboard return inserts newline. Send clears the draft and emits `aiux.composer.send`. Draft changes emit `aiux.composer.change`. Haptic on send.
**queue**: two TraceCollapsibles: "N to do" (list-todo, open) and "N completed" (list-checks, closed). Items: pending circle; in_progress circle-dot, running only when `streaming`; completed circle-check. An item with a description is itself collapsible. Hide empty sections.
**reasoning**: no text yet: plain TraceLine "Thinking" running with spinner. With text: TraceCollapsible; streaming: spinner, "Thinking", open; done: circle-check, "Thought" or "Thought for Ns" (seconds rounded, minimum 1), closes. Content is markdown in muted text. Reader's toggle wins.
**sources**: TraceCollapsible, closed, globe icon "Used N sources" (singular "source"). Rows: globe, title or host, trailing arrow-up-right; press -> `aiux.citation.open`. Deduplicate by URL.
**stack-trace**: TraceCollapsible, closed, error status, circle-x, "Failed: <errorType: message>". Content: full error text, frames in monospace on muted background, internal frames dimmed; file reference is a button -> `aiux.stacktrace.openFrame`; copy button beside the trigger copies raw or formatted trace.
**subagent**: TraceCollapsible, closed. Title "Running the X agent" / "Ran the X agent" / "Failed to run the X agent", model badge, duration description ("48s", "1m 5s"). Content: task text, model and tool badges, nested Trace of calls, output in a code block.
**suggestion**: horizontally scrolling row, gap 8, scroll fade, hidden scrollbar, outline sm buttons that do not shrink; press -> `aiux.suggestion.select` with `prompt` or `label`.
**task**: TraceCollapsible, open while running or pending, closed when done unless the reader chose. Title is given text. Status running/error follows data. Items are TraceLines with search or file-text icon, file names as badges.
**terminal**: TraceCollapsible, terminal icon. Title: running "Running <command>", exit 0 "Ran <command>", non-zero "<command> exited with code N". Closed until output first arrives, then open once; reader's choice afterwards. Content: code block size sm, wrap, max height 256, ANSI colours, follows the end while running. Copy and clear buttons beside the trigger (`aiux.terminal.clear`).
**test-results**: TraceCollapsible, closed. Title "Ran N tests, M failed" (", K skipped" when any); error status if M > 0; running if any test runs. Suites are nested collapsibles "<file>, N tests, M failed", open when failed. Tests: check / x / circle-dashed / spinner; failed tests expand to an error code block (destructive).
**tool**: Title from state: input-streaming, input-available -> "Running <name>" running (if `streaming` is false: "Failed to run <name>" error); approval-requested -> render confirmation Item with approval title or "Run <name>?". **The reader must see what they approve**: the item always names the tool (description line "Tool: <name>", followed by the approval description) and, when there is input, shows it in a code block (size sm, wrap, max height 256) above the Deny and Approve buttons; approval-responded -> "Running <name>"; output-available -> "Ran <name>"; output-error -> "Failed to run <name>" error; output-denied -> "Denied <name>". `title` overrides. Plain TraceLine until output or error exists, then TraceCollapsible (closed) with terminal icon. Content: input and output as code blocks (size sm, wrap, max height 256); errorText in a destructive block. Never show raw JSON until expanded.
