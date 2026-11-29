# Writing element documentation

Two tools keep the element docs honest. The API reference is generated from
source, and tagged usage examples are compiled.

## API reference

Pages in [`reference/`](reference/README.md) are generated. Do not edit them.
After changing element sources, `design/elements.json`, `design/actions.json`,
the tokens or `adapters/shared/src/elements.ts`, regenerate and commit:

```sh
pnpm install                          # once; the generator uses TypeScript
node tools/gen-api-docs.mjs           # write
node tools/gen-api-docs.mjs --check   # fail if stale or incomplete
```

To improve the reference, improve the source:

- Descriptions come from doc comments: `/** */` in TypeScript, `///` or
  `/** */` in Swift, KDoc in Kotlin.
- An element page lists what its own file declares: `<id>.tsx`,
  `AIE<Name>.swift` and `AIE<Name>.kt`. Everything else public is on the
  primitives page.
- Events are found by following references in source. An action must be a
  string literal that is also a key in `design/actions.json`.
- The Swift and Kotlin reader handles the declaration styles in these
  libraries, not the whole of either language. If it misses a public name, the
  command fails and names it.

## Compiled examples

Add `check` after the language to compile a block:

````md
```tsx check
import { ToolView } from "@beyond-digital/aiux-web/elements";

export const example = (
  <ToolView data={{ id: "1", name: "ls", state: "output-available" }} />
);
```

```swift check
import SwiftUI
import AIUXElements

struct Example: View {
    var body: some View {
        AIEToolView(data: AIEToolData(id: "1", name: "ls", state: .outputAvailable))
    }
}
```

```kotlin check
import aiux.elements.elements.AIEToolView
import aiux.elements.model.AIEToolData
import androidx.compose.runtime.Composable

@Composable
fun Example() {
    AIEToolView(AIEToolData(id = "1", name = "ls"))
}
```
````

Untagged blocks are not compiled. The only tags are `tsx check`, `swift check`
and `kotlin check`; `check` on any other language is an error. Only Markdown
under `docs/elements/` is read.

Every block must compile on its own: include its imports and declare what it
uses.

| Language | How a block is compiled | Rules |
| --- | --- | --- |
| `tsx` | Its own module, type-checked with `strict` against the workspace package sources. | Web and Expo native entry points resolve. The Expo `.web` entry is not selected. |
| `swift` | Wrapped in `enum DocExampleN { }` in one temporary file of the `AIUXElementsTests` target. Imports move to the top of the file. | Write declarations only: types and functions. No top-level statements, stored `let` or `var`, `extension`, `@main` or `#Preview`. Imports are shared, so a missing import can go unnoticed if another block has it. Builds for macOS, so iOS-only API fails. |
| `kotlin` | One file per block with its own package, compiled with the Compose module's unit tests. | Top-level declarations only; no statements outside a function. A `package` line is ignored. Only the Compose elements module and its dependencies are available. |

## Run the checks

```sh
node tools/check-doc-examples.mjs                      # every language
node tools/check-doc-examples.mjs --only=ts            # ts, swift or kotlin
node tools/check-doc-examples.mjs --only=ts web.md     # paths containing web.md
```

Errors name the Markdown file and line. Temporary files are removed afterwards,
including after a failure. Run one check at a time: they share temporary paths.

- TypeScript needs `pnpm install` and no build.
- Swift needs Xcode with the macOS 15 SDK or later.
- Kotlin needs JDK 17 and the Android SDK (`JAVA_HOME`, `ANDROID_HOME`).

CI runs the reference check in "Generated sources are current", and the example
checks in the JavaScript, Swift and Kotlin jobs.
