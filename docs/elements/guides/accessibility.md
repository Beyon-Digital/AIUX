# Accessibility

The elements are built to the rules in
[`design/elements/SPEC.md`](../../../design/elements/SPEC.md). This guide says what
the elements provide, what your host must still do, and what has not been
verified on devices yet.

## What the elements provide

These apply on every platform unless a row says otherwise.

- **Touch targets** are at least 44 points on Apple platforms and 48 dp on
  Android.
- **Labels.** Icon-only buttons have an accessibility label. Decorative icons are
  hidden from assistive technology. Web uses `aria-label` on icon controls.
- **Colour is never the only signal.** A running, failed or denied state has a
  word or an icon with it. Errors show the reason as text.
- **Sentence case** for every label and title, so screen readers read phrases
  rather than shouted words.
- **Reduced motion** is honoured. See [motion](motion.md).
- **Contrast.** The generator checks every foreground and background pair in the
  tokens. Hosts that override colours should check their own pairs too (see
  [theming](theming.md)).
- **Focus.** On web, the composer shows a focus ring on its container when the
  text area has keyboard focus.
- **Copy feedback.** On web, the copy button announces "Copied" through a polite
  live region when it succeeds.
- **Approvals.** The Approve and Deny buttons are labelled. They disable after one
  press, so a second press cannot send a second decision.

### Keyboard and text input

- **Hardware keyboard:** Enter sends, Shift+Enter inserts a newline. Enter during
  IME composition does not send.
- **Software keyboard:** the return key inserts a newline. Send is the button.
- **Web:** a message marks itself busy while it streams (`aria-busy`). The copy
  confirmation is announced through a polite live region.

## What your host must provide

The elements cannot know your product. Check these in your own code:

- **Your controls.** Any button, menu or toggle you add around an element needs a
  label and a 44 pt or 48 dp target.
- **Names for content.** Attachments, tools and files show the names you pass
  in. Give them real names, not identifiers.
- **Images.** Attachment and avatar images load automatically (see
  [security](security.md#known-gaps)). Give each one a name the screen reader can
  use, and an alternative when it is decorative.
- **Your own live updates.** If you announce a new message outside an element,
  keep the announcements short and do not repeat text the element already reads.
- **Text size.** Test at the largest system text size and at 200% zoom on web. Rows
  wrap, and the composer grows, but a fixed height in your layout will clip them.
- **Reduced motion and transparency.** Test with the system settings on. Do not
  add a longer animation behind a reduced-motion setting.
- **Focus order.** Keep the focus order the same as the visual order when you lay
  out parts yourself.

## Status

Web has automated tests for keyboard handling, motion and the conversation
semantics. Native checks are mostly manual, and several are open:

- Screen-reader passes (VoiceOver, TalkBack, and on web NVDA and VoiceOver) are
  not complete.
- Physical iOS and Android devices, iPad, and the iOS 18 runtime are not verified.
- A per-control audit of native labels is not complete.
- Dynamic Type and font-scale passes for every element are not complete.
- The Expo bridge adds no accessibility props of its own. The native view inside
  it supplies the labels, so check accessibility on the simulator or emulator
  build you ship.

The full checklists, with their status, are in
[`docs/renderers/accessibility.md`](../../renderers/accessibility.md).

## Long conversations

The SwiftUI transcript is not lazy yet, so very long histories are slow to
traverse with VoiceOver. Until it is paged, keep long histories out of one view,
or load older messages on demand. See the open items in
[`TASKS.md`](../../../TASKS.md).
