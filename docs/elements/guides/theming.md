# Theming

Every colour, radius and spacing value comes from one source,
[`design/tokens/aiux.tokens.json`](../../../design/tokens/aiux.tokens.json). The
generator writes the per-platform palettes and checks contrast pairs. Do not edit
the generated files. To change the look of your app, override the roles at
runtime as described below.

| Platform | Where colours come from | Override with |
| --- | --- | --- |
| Web | CSS custom properties (`--background`, `--primary`, `--muted-foreground`, `--syntax-*`, `--radius`), with defaults from `tokens.css` | Set the property on `:root` or any container |
| SwiftUI | `AIEPalette.light` and `AIEPalette.dark` | `.aieTheme(AIEThemeValues(light:dark:))` |
| Compose | `AIEPalette.Light` and `AIEPalette.Dark` | `AIETheme(light = ..., dark = ...)` |
| Expo | Native defaults | The `theme` prop on any element view |

## Dark mode

Each platform follows the system appearance unless you say otherwise.

- **Web.** The default tokens switch on the `.dark` and `.light` classes and on
  `prefers-color-scheme: dark`. A `.dark` class on a parent makes a subtree dark
  regardless of the system. A property you set yourself applies in every scheme
  unless you scope it, so set it for `.dark` as well.
- **SwiftUI.** Views read the palette for the current `ColorScheme`. Set
  `.preferredColorScheme` on a parent to force one.
- **Compose.** `AIETheme(darkTheme = ...)` picks the palette. The default is the
  system setting.
- **Expo.** Set `colorScheme` in the `theme` prop: `"light"`, `"dark"` or
  `"system"`.

## Web

AIUX never declares these properties on your page. Element roots and portals
(`.aie`) and conversations (`.aiux`) declare defaults under other names
(`--aie-default-background` and so on), and the styles read
`var(--background, var(--aie-default-background))`. A property you set on `:root`,
on a container or on an element root therefore wins, whatever the load order.
It also means that elements pick up properties of the same name which your app
already defines. Their values must be complete CSS colours, not bare channels
such as `0 0% 100%`.

```css
/* In your app stylesheet */
:root {
  --primary: oklch(0.55 0.2 290);
  --primary-foreground: oklch(0.99 0 0);
  --radius: 0.75rem;
}

.dark {
  --primary: oklch(0.75 0.15 290);
}

/* A scoped theme for one part of the page */
.support-panel {
  --background: oklch(0.97 0.01 250);
}
```

Element roots carry a `data-slot` attribute and an `aie` class. Target
`data-slot` rather than internal class names. If you use parts from
`@beyond-digital/aiux-web/ui` on their own, put them inside an element with the
`aie` class, which gives them their defaults and reset.

The stylesheet also works inside a shadow root: add it to the shadow root as it
is. Properties set outside the shadow root inherit into it, but a `.dark` class
outside it is not seen, so put the class inside.

If you change `tokens.css` itself, regenerate with
`node tools/gen-tokens.mjs`. Overriding at runtime is usually enough.

## SwiftUI

`AIEPalette` is a public struct with `public var` roles. Copy a palette and
change the roles you want, then pass both palettes to `.aieTheme`. Views read the
palette for the current appearance.

```swift check
import SwiftUI
import AIUXElements

struct BrandedChat: View {
    let chat: AIEChatData

    var body: some View {
        AIEChatView(data: chat)
            .aieTheme(AIEThemeValues(light: Self.brandLight(), dark: .dark))
    }

    private static func brandLight() -> AIEPalette {
        var palette = AIEPalette.light
        palette.primary = Color(red: 0.49, green: 0.23, blue: 0.93)
        return palette
    }
}
```

`.aieTheme` applies to the view and its children. Put it at the root of the
screen so every element inherits the same palette.

## Compose

`AIETheme` is an optional wrapper. Without it, elements follow the system
appearance with the default palettes. With it, you choose both palettes and,
optionally, the motion (see [motion](motion.md)).

```kotlin check
import aiux.elements.elements.AIEChatView
import aiux.elements.model.AIEChatData
import aiux.elements.theme.AIEPalette
import aiux.elements.theme.AIETheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color

@Composable
fun BrandedChat(chat: AIEChatData) {
    AIETheme(
        light = AIEPalette.Light.copy(primary = Color(0xFF7C3AED)),
        dark = AIEPalette.Dark.copy(primary = Color(0xFFA78BFA)),
    ) {
        AIEChatView(data = chat, modifier = Modifier)
    }
}
```

## Expo

The `theme` prop on an element view takes a preset name, or an `AIUXThemeInput`
object. For element views, only `colors` and `colorScheme` apply. Other roles
(spacing, radius and so on) are ignored by element views.

```tsx check
import { AIChat } from "@beyond-digital/aiux-expo/elements";
import type { ChatData } from "@beyond-digital/aiux-expo/elements";

const chat: ChatData = {
  messages: [{ id: "m1", role: "assistant", text: "Ready when you are." }],
};

export function BrandedChat() {
  return (
    <AIChat
      key="brand-demo"
      data={chat}
      theme={{
        colors: {
          accent: "#7c3aed",
          userSurface: "#ede9fe",
        },
        colorScheme: "system",
      }}
    />
  );
}
```

`colors` may also be keyed by scheme: `colors: { light: { accent: "#7c3aed" }, dark: { accent: "#a78bfa" } }`.
Colour values are CSS-style strings (`#rgb`, `#rrggbb`, `#rrggbbaa`, `rgb()` or
`rgba()`). The roles are `background`, `surface`, `surfaceElevated`,
`userSurface`, `assistantSurface`, `accent`, `accentForeground`, `muted`,
`mutedForeground`, `border`, `destructive`, `destructiveForeground`, `success`,
`warning`, `foreground`, `inputSurface`, `codeSurface` and `codeForeground`.

Changing `colorScheme` after mount may not repaint the native view on iOS. See
[Expo](../expo.md).

## Composer glass (SwiftUI only)

On iOS 26 and macOS 26 or later, built with Swift 6.2 or later, the composer of a
chat can use the system Liquid Glass material. This is an owner-approved
exception to the no-glass rule, for the chat composer only. Android, Compose and
web use the solid bordered composer.

```swift
// Default: glass for the composer in a chat, solid elsewhere.
AIEChatView(data: chat)

// Solid everywhere.
AIEChatView(data: chat)
    .aieComposerStyle(.solid)

// Glass wherever the system has it, including a composer on its own.
AIEPromptInputView(data: input)
    .aieComposerStyle(.glass)
```

`AIEComposerStyle` has three cases:

- `.automatic` (default). Glass for the composer of a chat or a composer dock,
  solid for a composer on its own.
- `.glass`. Glass wherever the system supports it.
- `.solid`. The bordered composer everywhere.

On iOS 18 to 25, and in builds with an older Xcode, every style draws the solid
composer.

Glass rules that the element views follow:

- The composer floats 8 to 12 points above the bottom safe area and the keyboard.
  The transcript scrolls underneath it.
- No glass on glass. Controls inside the composer stay plain. Send stays a solid
  primary button.
- No custom blur, tint gradients or imitation glass.
- The last message, the scroll-to-end button and follow-at-end stay clear of the
  composer. Reduce Transparency and Increase Contrast must stay legible.

Use `.aieComposerDock { ... }` to pin a composer to the bottom of a conversation
you build yourself. It uses the system bar with a soft edge when glass is on,
and a solid inset when it is off.

```swift
AIEMessageScroller(/* ... */)
    .aieComposerDock {
        AIEPromptInputView(data: input)
    }
```
