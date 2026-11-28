# AIUX: AI Elements component library (SwiftUI, Compose, Expo, web)

## Context

You want the shadcn [AI Elements](https://ui.shadcn.com/docs/ai-elements/base/chat) set as a native library for Swift, Kotlin and Expo, with shadcn on web and Expo web, built mostly by lighter models that I orchestrate and review.

AIUX already has a Rust core, a typed event protocol, UniFFI/wasm bindings, SwiftUI, Compose, web and Flutter renderers, an Expo bridge, transports, conformance fixtures and a release pipeline. We extend it.

Gaps today:
- Only a whole-conversation view is public. No composable component library.
- No shadcn or Tailwind, and no Expo web.
- No reasoning, plan, task, suggestions, terminal and most other elements, in protocol or UI.
- No shared design tokens, weak native markdown, no syntax highlighting.
- Action IDs differ between renderers. Native auto-scroll ignores the reader's position.

## Your decisions

| Topic | Choice | Alternatives considered |
|---|---|---|
| API shape | **Both layers**: composable components, plus the session-driven `AIConversation` rebuilt on them | Ready-made only (least work, no composition). Nested React Native JSX (riskiest bridge layout) |
| Look | **shadcn neutral**, tokenised and re-themeable | DESIGN.md palette; both presets |
| iOS minimum | **18** | 16, 17 |
| Disk | **You free 30+ GB** before the build starts (15 GB free now) | Work within limit; CI builds |

## My calls (check these)

- Apple UI is SwiftUI, Android UI is Jetpack Compose. Both component libraries work **without** the Rust core.
- Native types are prefixed `AIE` (`AIEMessage`, `AIEReasoning`) to avoid clashes with SwiftUI types, existing AIUX types and the single-module Expo pod. Expo JS names are `AIMessage`, `AIReasoning`. Web keeps shadcn names.
- Web uses the **Radix** variant. Your link is Base UI, the docs show the same UI and code for both (checked on Chat), and DESIGN.md requires Radix.
- Native feel over pixel copying: system menus, bottom sheets or popovers instead of hover cards, long-press message actions, haptics on send and approve, Dynamic Type, VoiceOver and TalkBack, 44 pt / 48 dp targets.
- DESIGN.md conflicts:

| Conflict | Resolution |
|---|---|
| Shimmer and scroll-fade use gradients; shimmer and the reasoning spinner loop | Keep (this is how shadcn shows "running"); shimmer off under reduced motion |
| shadcn animates collapsible height | Fade content only |
| Neutral muted text (about 4.35:1) and light focus ring (about 2.6:1) fail contrast | Darken both tokens; generator checks contrast |
| shadcn scroll button takes 400 ms; icons use stroke 2 | 200 ms; keep stroke 2, themeable |

- Breaking changes, released as 0.3.0 with migration notes: iOS 18, React 19, web DOM and CSS, action IDs, protocol 0.2.

## Scope

**21 elements:** Chain of Thought, Chat, Checkpoint, Confirmation, Context, File Tree, Inline Citation, Message, Model Selector, Plan, Prompt Input, Queue, Reasoning, Sources, Stack Trace, Subagent, Suggestion, Task, Terminal, Test Results, Tool.

**Primitives:** Message Scroller, Message, Bubble, Attachment, Marker, Input Group, Code Block, Trace, Markdown, shimmer, scroll-fade, Button, Badge, Item, Progress, Collapsible, Menu, Popover/Sheet, Spinner.

**Not included:** Questionnaire, AI SDK demo helpers, Flutter elements (new parts show its placeholder), plain React Native CLI bridge, standalone Expo Message Scroller with React Native children (scrolling ships in Chat and `AIConversation`), math, diagrams, markdown images, cross-block native text selection, web virtualisation, new voice features, hosted shadcn registry, restyled Surface nodes (theme mapping only).

## Architecture

Each element has three things on every platform: a serialisable data model, composable slot components, and a data view `(data, onEvent)`.

| Piece | Location |
|---|---|
| Tokens | `design/tokens/aiux.tokens.json` + `tools/gen-tokens.mjs` → CSS, Swift, Kotlin |
| Contract | `design/elements.json`, `design/elements/<id>.md` (100 lines max), `design/actions.json`, `design/fixtures/` |
| Generators | `tools/gen-icons.mjs` (Lucide to native paths), `tools/gen-registries.mjs` (barrels, galleries, Expo wrappers) |
| TS data types | `adapters/shared/src/elements/<id>.ts` |
| SwiftUI | New target `AIUXElements` in `renderers/swiftui`; `AIUXSwiftUI` depends on it (`#if canImport`, because the pod compiles one module) |
| Compose | New module `renderers/compose-elements` (`in.beyondigital.aiux:elements`); `renderers:compose` exposes it |
| Web | `renderers/web`: real registry items in `src/components/ui/`, elements in `src/elements/`; keep package name and `AIConversation` API; add `./elements`, `./ui`; precompiled Tailwind v4 CSS with no global reset |
| Expo | One generic native view (`element`, `propsJson`, `onElementEvent`) with generated typed wrappers; web wrappers over `aiux-web`, routed by the `browser` export condition |
| Galleries | `examples/web`, new SwiftUI app in `examples/ios-native`, new `examples/android-gallery`, `examples/expo` |

**Reuse:** session stores, `AIConversation` views, composer toolbar, theme JSON parsers (`bridges/expo`), session registries, web `useFileDrop`/`useCopyToClipboard`, URL allowlists, transports, adapters, conformance fixtures, release tooling.

### Protocol 0.2

- Eight new part kinds: `reasoning`, `steps` (chain of thought, plan, task, queue, subagent), `checkpoint`, `suggestions`, `fileTree`, `stackTrace`, `terminal`, `testResults`.
- No new events. `text.delta` also appends to reasoning and terminal; optional tool input on `tool.progress`, usage on `run.completed`, attachment state and progress.
- Derived, not stored: tool UI states (from tool + approval), sources (grouped citations), inline citations (`aiux-cite:<id>` links).
- The core accepts 0.1 and 0.2; old cores reject 0.2 explicitly (ADR 0003).
- One action vocabulary: `aiux.composer.send`, `aiux.composer.cancel`, `aiux.approval.resolve`, `aiux.checkpoint.restore`.
- New ADRs: 0008 (protocol 0.2), 0009 (component layers and Expo views; amends 0002).
- Main files: `core/rust/protocol/src/{entities,events,lib}.rs`, `core/rust/reducer`, generated schemas and TS types, `adapters/ai-sdk`, each renderer's models, fixtures (re-blessed, diff reviewed).

### Hard parts (spiked before fan-out)

| Risk | Approach | Fallback |
|---|---|---|
| Expo native view height in React Native layout | `@expo/ui` `Host matchContents` with a registered custom view (docs read are SDK 58; confirm on 57) | Shadow-node sizing, then an `onContentSize` event |
| iOS message scroller | iOS 18 `ScrollPosition`, scroll geometry and phase APIs, trailing spacer for the 64 pt turn anchor | `UICollectionView` wrapper |
| Android message scroller | Keyed `LazyColumn`, release follow on drag, same spacer anchor | Custom layout state |
| Markdown | Web Streamdown + Shiki; Apple `AttributedString` with own block renderer; Android `org.jetbrains:markdown` with own renderer; small shared-fixture code lexer natively | Swap parser after spike |
| Keyboard | Hardware Enter sends, Shift+Enter newline, never during IME composition | `UITextView` wrapper |
| Expo web full conversation | Wrap web `AIConversation` with the wasm core under Metro | Ship element wrappers only, and tell you |

## Build orchestration

| Role | Work |
|---|---|
| **Me** | Contracts, manifests, build files, generators, git, builds, review, screenshots |
| **Haiku** | Specs, data types, renderer models, simple primitives, 15 elements on each of 3 platforms, tests, docs |
| **Sonnet** | Spikes, Rust protocol, shadcn vendoring, Trace, code, markdown, scroller, input group, overlays, exemplar, 5 complex elements, session layer, Expo bridge |

Haiku writes most files by count; the Sonnet pieces are fewer but heavy.

| Wave | Content | Models | Gate |
|---|---|---|---|
| 0 | Branch, design doc to `docs/superpowers/specs/`, task briefs, baseline build, ADRs, tokens, generators, empty modules, iOS 18 bumps | Me | Baseline green |
| 1 | Spikes: Expo sizing and web, Swift scroller and keys, Compose scroller, markdown | 4 Sonnet | Go or fallback |
| 2 | Rust protocol and fixtures; shadcn vendoring; element specs, data types and fixtures | Sonnet + Haiku | Cargo, conformance, spec review |
| 3 | Primitives per native platform | Sonnet hard, Haiku simple | Compile, tests, screenshots; APIs frozen |
| 4 | **Tool** end to end on all platforms as the exemplar | 1 Sonnet | I review code and screenshots |
| 5A | Chain of Thought, Reasoning, Plan, Task, Queue, Subagent, Sources | Haiku | Per-batch build and review |
| 5B | Terminal, Stack Trace, Test Results, File Tree | Haiku | Same |
| 5C | Checkpoint, Confirmation, Context, Suggestion | Haiku | Same |
| 5D | Chat, Message, Prompt Input, Model Selector, Inline Citation | Sonnet | Same |
| 6 | Session mapping and rebuilt `AIConversation` per renderer; action IDs; examples | Sonnet, Haiku | Conformance, snapshots, live streaming |
| 7 | Expo integration, CI, release scripts, notices, docs, `TASKS.md` | Sonnet, Haiku | Full test run and checklist |

**Rules for agents**
- One shared checkout (no worktrees, to save disk). Every brief lists the only files that agent may write, plus the spec and exemplar to follow.
- Shared files (manifests, registries, barrels, tokens, generated code) are mine. Agents never run git or install dependencies.
- Per-element files: `renderers/web/src/elements/<id>.tsx`, `AIE<Name>.swift`, `<Name>.kt`, and one test each. Primitive changes are requested from me.
- At most 8 agents at once. Agents report only status and paths. Native builds run once per batch, by me.
- After two failed fixes, a Haiku task moves to Sonnet. If most native work in 5A needs this, I tell you before changing the model split.
- Local commit per wave on `feat/ai-elements`. No push or PR unless you ask.

## Setup (approving this plan approves these downloads)

- Check free disk first; stop if under 30 GB.
- npm packages via `npx pnpm@10.27.0`: existing install, plus Tailwind v4, Radix, Lucide, Shiki, Streamdown, `@shadcn/react`, class utilities, `@expo/ui`, Expo web dependencies.
- shadcn registry items from ui.shadcn.com.
- Rust targets `aarch64-apple-ios`, `aarch64-apple-ios-sim`, `aarch64-linux-android`, `wasm32-unknown-unknown`; `wasm-bindgen-cli` 0.2.129; any NDK helper the Kotlin script needs.
- Gradle/Maven and CocoaPods dependencies.
- iOS 27.2 simulator and an Android AVD are already installed. Simulator commands need to run outside my command sandbox.
- Disk hygiene: arm64/simulator targets only, one DerivedData folder, one device per platform, clean this project's build outputs between waves.

## Verification

- **Rust:** `cargo fmt --all -- --check`; `cargo clippy --workspace --all-targets -- -D warnings`; `cargo test --workspace`; `cargo run -p aiux-protocol --bin gen-schemas`; `cargo run -p aiux-conformance -- verify conformance/fixtures conformance/expected`
- **JS and web:** `pnpm build`, `pnpm typecheck`, `pnpm test`, `node tools/validate-protocol.mjs`, `node tools/release-check.mjs`
- **Swift:** `swift test --package-path renderers/swiftui` and an iOS Simulator `xcodebuild`
- **Kotlin:** `JAVA_HOME=/opt/homebrew/opt/openjdk@17 ./gradlew :renderers:compose-elements:testDebugUnitTest :renderers:compose-elements:assembleDebug :renderers:compose:test`
- **Expo:** `prepare-ios.sh`, run the example on iOS simulator, Android emulator and web; confirm elements resize while streaming and expanding
- **Behaviour:** one scripted streaming conversation on each platform: follow at live edge, release on scroll, turn anchoring, history prepend, approve/deny, stop, Enter and Shift+Enter
- **Visual:** compare with the live shadcn pages; web at 375 and 1280 px, simulator and emulator, light and dark; reduced motion, contrast, keyboard path; DESIGN.md hex lint (generated tokens excluded)

I report anything not tested, including physical devices and manual screen-reader passes.

## Risks

- This is large (21 elements across 3 renderers plus Expo) and will use real quota even with Haiku. Waves are checkpoints where you can stop with working output.
- Haiku may struggle with current SwiftUI and Compose APIs; the exemplar and per-batch compile limit the damage.
- Expo lists with many native views may be slow; use `AIConversation` for long transcripts.
- The current Compose and Kotlin versions may constrain libraries; upgrade only if a spike requires it.
