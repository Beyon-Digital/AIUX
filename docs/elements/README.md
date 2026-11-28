# Element libraries

AIUX ships one set of AI interface elements for four platforms: web, SwiftUI,
Jetpack Compose and Expo. Each element takes a serialisable data model and
reports interactions as `{ action, payload }`. The data contract is
[`adapters/shared/src/elements.ts`](../../adapters/shared/src/elements.ts), the
visual and behaviour spec is [`design/elements/SPEC.md`](../../design/elements/SPEC.md),
and the decision is [ADR 0009](../adr/0009-element-libraries.md). The element
libraries do not depend on the Rust core. The session-driven conversation
(`AIConversation`) maps protocol parts onto the same elements.

## Status

- Web, SwiftUI and Compose: source and unit tests are in the repository.
- Expo: the element bridge is in the repository. **Expo native builds are not
  yet verified, and element views have not been run on physical devices.**
  Treat the Expo element path as unverified until a native build has been run.
- Element galleries run on simulators and emulators. Physical iOS and Android
  devices are not verified.

## What exists

| Platform | Package or module | Import | Minimum platform |
| --- | --- | --- | --- |
| Web | `@beyond-digital/aiux-web` | `@beyond-digital/aiux-web/elements` | React 19 (peer `>=19`) |
| SwiftUI | `AIUXElements` product in [`renderers/swiftui`](../../renderers/swiftui) | `import AIUXElements` | iOS 18, macOS 15 |
| Compose | `in.beyondigital.aiux:elements`, module [`renderers/compose-elements`](../../renderers/compose-elements) | `aiux.elements.*` | Set by the module (`minSdk` 24) |
| Expo | `@beyond-digital/aiux-expo` | `@beyond-digital/aiux-expo/elements` | Expo SDK 57, React Native 0.86 |

### Element groups

Each group lists the element names as they appear on web. SwiftUI and Compose
use the same names with an `AIE` prefix; Expo uses `AI` followed by the name.

| Group | Elements |
| --- | --- |
| Conversation | `chat`, `message`, `prompt-input`, `suggestion` |
| Reasoning and process | `reasoning`, `chain-of-thought`, `plan`, `task`, `queue`, `subagent` |
| Tools and results | `tool`, `terminal`, `test-results`, `stack-trace`, `confirmation`, `checkpoint` |
| Context and sources | `context`, `inline-citation`, `sources`, `file-tree`, `model-selector` |

That is 21 elements. Each has a data view that takes the whole data model:
`ChatView` on web, `AIEChatView(data:onEvent:)` in SwiftUI,
`AIEChatView(data, onEvent, modifier)` in Compose, and `AIChat` in Expo. Lower
level composable pieces (trace lines, collapsibles, buttons, bubbles, markdown,
the message scroller) are available on each platform. See the per-platform
pages for the exact names.

### Events

Every interaction leaves an element as `{ action, payload }`. The action ids are
defined in [`design/actions.json`](../../design/actions.json). The ones most
hosts handle are:

| Action | Emitted by | Payload |
| --- | --- | --- |
| `aiux.composer.send` | `prompt-input`, `chat` | `text`, `attachmentIds`, `modelId?`, `effortId?` |
| `aiux.composer.cancel` | `prompt-input` while streaming | none |
| `aiux.approval.resolve` | `confirmation`, `tool` (approval) | `approvalId`, `decision` (`approved` or `rejected`) |
| `aiux.checkpoint.restore` | `checkpoint` | `checkpointId` |
| `aiux.citation.open` | `inline-citation`, `sources` | `sourceId`, `url` |
| `aiux.message.retry` / `.copy` / `.feedback` | `message` | `messageId` (and `value` for feedback) |
| `aiux.terminal.clear` | `terminal` | none |

Elements do not run actions themselves. The host decides what a send, an
approval or a restore means.

## Install

### Web

```sh
pnpm add @beyond-digital/aiux-web react@19 react-dom@19
```

Import the stylesheet once, then the elements:

```ts
import "@beyond-digital/aiux-web/styles.css";
import { ChatView } from "@beyond-digital/aiux-web/elements";
```

Use the release candidate version that matches your core. The workspace
packages are at `0.2.0-rc.1`.

### SwiftUI

The element library is a separate product with no dependency on the core. Add
the package from a source checkout and link the `AIUXElements` product:

```swift
// Package.swift
dependencies: [
    .package(path: "path/to/AIUX/renderers/swiftui"),
],
targets: [
    .target(name: "YourApp", dependencies: [
        .product(name: "AIUXElements", package: "swiftui"),
    ]),
]
```

Add `AIUXSwiftUI` as well if you also use the session-driven `AIConversation`.

### Compose

The Gradle module is `renderers/compose-elements`, published as
`in.beyondigital.aiux:elements` at the same version as the other modules.

```kotlin
// From a source checkout
implementation(project(":renderers:compose-elements"))

// From a published build
implementation("in.beyondigital.aiux:elements:0.2.0-rc.1")
```

### Expo

```sh
npx expo install @beyond-digital/aiux-expo@0.2.0-rc.1
npx expo prebuild
```

The element views are native. Expo Go cannot load them; use a development
build. Native builds are not yet verified (see [Status](#status)).

## Theme with design tokens

All colours, spacing, type and motion come from one source:
[`design/tokens/aiux.tokens.json`](../../design/tokens/aiux.tokens.json).
Do not edit the generated files. Regenerate them with:

```sh
node tools/gen-tokens.mjs           # write outputs
node tools/gen-tokens.mjs --check   # fail if outputs are stale
```

The generator writes:

- `renderers/web/src/styles/tokens.css`: `:root` custom properties
  (`--background`, `--primary`, `--muted-foreground`, `--syntax-*`, `--radius`)
  with a `.dark` block and a `prefers-color-scheme: dark` block.
- `renderers/swiftui/Sources/AIUXElements/Generated/AIETokens.swift`:
  `AIEPalette.light` and `AIEPalette.dark`.
- `renderers/compose-elements/src/main/kotlin/aiux/elements/theme/AIETokens.kt`:
  `AIEPalette.Light` and `AIEPalette.Dark`.

To change the look of an app without changing the source tokens, override the
roles at runtime:

- **Web:** redeclare the custom properties (`--primary`, `--background` and so
  on) in your own stylesheet after the AIUX stylesheet, on `:root` or on a
  scoped container, or change `tokens.css` and regenerate.
- **SwiftUI:** `.aieTheme(AIEThemeValues(light: myLight, dark: myDark))`. Build
  each `AIEPalette` with the 17 colour roles.
- **Compose:** `AIETheme(darkTheme, light = myLight, dark = myDark) { ... }`.
- **Expo:** the `theme` prop on any element, typed as `AIUXThemeInput`. Set
  `colors`, `radius`, `spacing`, `motion`, `density` or `colorScheme`.

Contrast pairs are enforced by the generator. Reduced motion is honoured on
every platform.

## Run the galleries

Each platform has a gallery that renders every element with sample data.

- **Web:** build the web package once, then start the gallery build from
  `examples/web`:

  ```sh
  pnpm --filter @beyond-digital/aiux-web run build
  cd examples/web
  pnpm exec vite --mode gallery
  ```

  Open the URL Vite prints. The gallery is `gallery.html` and its entry is
  `src/gallery/main.tsx`.

- **Android:** from the repository root, install the debug build on an
  emulator or device:

  ```sh
  ./gradlew :examples:android-gallery:installDebug
  ```

- **iOS:** open `examples/ios-native/Gallery/AIUXGallery.xcodeproj` in Xcode,
  choose an iOS 18 or later simulator, and run the `AIUXGallery` target.

- **Expo:** from `examples/expo`, run `pnpm ios` or `pnpm android` to build the
  development client, then start Metro with `pnpm start`. Switch on
  "show element gallery" in the app. Expo native builds are not yet verified.

## Per-platform pages

- [Web](web.md): data views, composable parts, styling
- [SwiftUI](swiftui.md): data views, theme, events
- [Compose](compose.md): data views, composables, theme
- [Expo](expo.md): native element views, props, sizing
- [Migration to 0.3](migration-0.3.md): changes from the earlier renderers
