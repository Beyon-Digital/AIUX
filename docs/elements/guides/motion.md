# Motion

Motion in the element libraries is small and short. Its job is to show what
changed, not to decorate. The spec is in
[`design/elements/SPEC.md`](../../../design/elements/SPEC.md#rules-for-every-element),
and the timings come from the generated tokens in
[`design/tokens/aiux.tokens.json`](../../../design/tokens/aiux.tokens.json).

## Defaults

| Motion | Duration | Easing | Where |
| --- | --- | --- | --- |
| Collapsible open | 200 ms | ease-out | Reasoning, tool and terminal rows, test suites, file-tree folders, queue sections |
| Collapsible close | 160 ms | ease-out | The same, reversed |
| Chevron rotation | Same as open or close | Same | The trigger chevron rotates 90 degrees |
| Shimmer | 2000 ms, loops | Highlight sweeps in reading direction | Running titles, "Thinking" |
| Scroll-to-end button | 200 ms | Fade and scale | Appears when the reader is not at the end |
| Other transitions | 120 to 200 ms | ease-out | Opacity and transform only |

The web ease-out is `cubic-bezier(0, 0, 0.2, 1)`.

### What animates

- **Collapsibles** animate height from 0 to the content height, with the content
  fading from 0 to 1 opacity. Closing reverses the motion. Content is clipped
  while it moves and is not read by screen readers once it starts closing.
- **Content that is open on first render** appears without animation.
- **Content that grows while open** (streaming text inside an open reasoning
  block) resizes at once. It does not animate each change.
- **Automatic** open and close, such as reasoning finishing, animate the same way
  as a press by the reader.

Element views use the same defaults on every platform, so a reasoning block
closes in 160 ms on web, SwiftUI and Compose.

## Reduced motion

The system setting is honoured on every platform.

- **Web.** `prefers-reduced-motion: reduce` makes collapsibles instant with no
  height animation and no fade. Other animations drop to 1 ms, and shimmer stops.
- **SwiftUI.** When Reduce Motion is on, collapsible motion is `none`, whatever
  `.aieMotion` says.
- **Compose.** When the system's remove-animations setting is on, collapsible
  motion is `AIEMotionSettings.None`, whatever the theme says.
- **Expo.** The native views inside the bridge use the same native code, so the
  same system setting applies. The bridge does not expose a motion option to
  element views (see below).

Reduced motion is not a setting you turn on in the library. It follows the
device. Test it with the system setting on.

## Turning motion off, or changing it

### Web

Set the collapsible durations on `:root`, or on a scoped container. A value of
`0ms` turns collapsible motion off.

```css
/* Turn collapsible motion off for the whole app */
:root {
  --aie-collapse-open: 0ms;
  --aie-collapse-close: 0ms;
}

/* Or make it slower inside one panel */
.transcript {
  --aie-collapse-open: 320ms;
  --aie-collapse-close: 240ms;
  --aie-collapse-easing: ease-in-out;
}
```

Load your stylesheet after `@beyond-digital/aiux-web/styles.css` so the values win.

### SwiftUI

Set the motion on a view. The setting applies to the view and its children. It
takes seconds, as `Double`. Zero is instant. The system Reduce Motion setting
still wins.

```swift
// Off
ContentView().aieMotion(.none)

// Custom durations, in seconds
ContentView().aieMotion(AIEMotionSettings(collapseOpen: 0.3, collapseClose: 0.2))
```

### Compose

Pass the motion to `AIETheme`. It takes milliseconds, as `Int`. Negative values
are rejected.

```kotlin check
import aiux.elements.elements.AIEChatView
import aiux.elements.model.AIEChatData
import aiux.elements.theme.AIEMotionSettings
import aiux.elements.theme.AIETheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier

@Composable
fun QuietChat(chat: AIEChatData) {
    AIETheme(motion = AIEMotionSettings.None) {
        AIEChatView(data = chat, modifier = Modifier)
    }
}

@Composable
fun SlowerChat(chat: AIEChatData) {
    AIETheme(motion = AIEMotionSettings(collapseOpen = 300, collapseClose = 250)) {
        AIEChatView(data = chat, modifier = Modifier)
    }
}
```

### Expo

Element views do not take a motion option in this release. The theme's `motion`
field applies to the session-driven view; element views apply only colours and
the colour scheme. Native Reduce Motion still applies. To change durations, use the SwiftUI or
Compose element views directly.

## Rules for new motion

When you add motion in the host app next to the elements, follow the same rules:

- 120 to 200 ms, ease-out, opacity and transform only.
- Do not animate layout that streams. Let the content grow and let the reader
  see it.
- Honour reduced motion. Do not put a longer animation behind it.
