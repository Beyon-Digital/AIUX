# AIUX — Execution Tracker

Progress ledger for the multi-session build of `docs/PLAN.md`. **Update rules:**
whoever does the work edits the row in the same PR — mark `[x]` with the PR link,
or `[~]` plus a note when partially landed. New session? Read `docs/PLAN.md`
first, then this file; pick the lowest-numbered unblocked phase.

Legend: `[ ]` todo · `[~]` in progress · `[x]` done · `(_)` blocked/skipped (note why)

## Status snapshot

- Current phase: **COMPLETE** — all 12 PRs merged to `main` (2026-10-02);
  `v0.1.1` published (npm `latest` + GitHub release) after owner approval
  2026-10-03; `v0.1.0` immutable tag/draft preserved by design.
  `v0.2.0-rc.1` release candidate published (npm `next` + GitHub prerelease).
  `v0.3.0` stable release prepared 2026-11-29 (owner approved with device and
  screen-reader checks open).
- Branching model: one draft PR per phase, branched off `main` (or off the prior
  open phase branch when it is still unmerged — keep PRs stackable and small).
- Parallel lanes: SwiftUI (PR 4) ∥ Compose (PR 5) after PR 3; Web/WASM lane
  runs parallel to Phase 1 via the frozen `AiuxSession` contract. Expo (PR 6)
  needs PRs 4+5.
- Constraints: Linux dev box — Rust/Kotlin/WASM/Web/Compose verifiable locally;
  Swift compile + iOS verify via macOS CI runners only. UniFFI version is pinned —
  do not bump without compat CI.
- Frozen contracts: `AiuxSession` facade + `ProtocolError`/`DispatchReport`
  signatures (core/rust/session, core/rust/protocol) — never change without an
  ADR; bindings code against them.

## Phase 0 — Repository + engineering foundation → PR 1

- [x] Monorepo layout per plan §2 (all dirs scaffolded)
- [x] Cargo workspace (9 core crates + `bindings/wasm`)
- [x] pnpm workspace (bridges, transports/javascript, adapters, web, examples)
- [x] Gradle wrapper + root build (compose renderer, android example — JVM stubs)
- [x] SPM stubs (renderers/swiftui, examples/ios-native)
- [x] Formatters/linters (rustfmt.toml, clippy.toml, .editorconfig)
- [x] ADRs 0001–0006 (state engine, renderers, versioning, transport, FFI, surface)
- [x] CI workflows with timeout + concurrency guardrails (`ci.yml`, `release.yml`)
- [x] CODEOWNERS, .gitignore, blueprint (`.devin/blueprint.yaml`)
- [x] docs/PLAN.md + TASKS.md
- **Gate:** every empty/example target builds on CI — PR 1 must be green.

## Phase 1 — Protocol v1 + Rust core → PR 2

- [x] JSON schemas in `protocol/schemas/v1/` for all core entities + events
- [x] `aiux-protocol` — types, serde, protocolVersion, envelope validation
- [x] `aiux-session` — session state, ordering buffer, idempotency (eventId set)
- [x] `aiux-reducer` — deterministic `dispatch`/`dispatch_batch`
- [x] Tool/approval/artifact lifecycles (in `aiux-tools/-approvals/-artifacts`)
- [x] `aiux-surfaces` — initial Surface Schema primitives per plan §6
- [x] `aiux-persistence` — serialize/restore (JSON, canonical ordering)
- [x] Public API: `create_session / restore_session / dispatch /
  dispatch_batch / snapshot / serialize / reset` (plan §4)
- [x] Out-of-order handling: buffer or explicit recoverable error — never
  silent corruption
- [x] Conformance: `conformance/harness` fixture runner +
  `conformance/fixtures/*` + `conformance/expected/*` (plan §17 list)
- [x] Property/replay/serialization tests (plan §18)
- **Gate:** same event fixture → exact expected serialized state.
  **No UI begins before this gate passes.**

## Phase 2 — Native bindings → PR 3

- [x] UniFFI (pinned `=0.29.5`) — `AiuxSession` object: `create()`,
  `restore()`, `dispatch()`, `dispatchBatch()`, `snapshot()`, `serialize()`,
  `reset()`
- [x] Swift bindings + XCFramework/SPM packaging path (verified on macOS CI)
- [x] Kotlin bindings + Android library (AAR) packaging path
- [x] Binding smoke tests both languages (Kotlin JVM+CI; Swift macOS CI)
- **Gate:** Swift + Kotlin example tests can create session → dispatch fixture →
  snapshot → serialize → restore.

## Phase 3 — SwiftUI + Compose MVP → PRs 4 + 5 (parallel lanes)

- [x] SwiftUI: `AIConversation AIComposer AIMessage AIToolStatus AIApproval
  AIArtifactPreview AISurface AIContextBar` (plan §8)
- [x] Compose: same component set (plan §9)
- [ ] Fixture catalog both renderers: text, markdown, code, status, tool,
  approval, composer, context chip, surface/card/button
  - [x] SwiftUI: `AIFixturePlayer` + `AIUXFixtureCatalog` replaying
    `conformance/fixtures/*.json`; conformance parity test vs `expected/`
  - [x] Compose: `SnapshotMappingTest` replays all 21 fixtures; unknown
    node/part coverage
- [x] Theme contract mapping + light/dark (plan §7)
  - [x] SwiftUI: `AIUXTheme` roles (colors/typography/spacing/radius/motion/
    density), light + dark via `AIUXColor`
  - [x] Compose: `AIUXTheme` §7 roles → Material3, light + dark
- [x] Examples: ios-native app, android-native app
  - [x] ios-native: real app over UniFFI (conversation + fixture gallery +
    agent log), headless `swift run AIUXExample` scenario gate
  - [x] android-native: mocked agent script + fixture browser (emulator-verified)
- **Gate:** mocked agent interaction end-to-end on both platforms: user prompt →
  stream → tool start/finish → approval → approve → render result.
  - [x] iOS (`AIUXExample` scenario + XCTest, verified on macOS CI)
  - [x] Android (mocked agent script verified on `vendor_v3` emulator)

## Phase 4 — Expo SDK 57 bridge → PR 6

- [x] `@beyond-digital/aiux-expo` — Expo Modules native view
- [x] `<AIConversation sessionId theme context capabilities onAction />`
- [x] iOS: Expo view → SwiftUI hosting → AIUXSwiftUI → core
- [x] Android: Expo view → ComposeView → AIUXCompose → core
- [x] JS transport adapter + event buffer + `dispatchBatch` flush policy
  (16–50 ms coalescing + size cap; FIFO drain keeps ordering, failures
  requeue for the next flush — event-id dedup makes replays safe)
- [x] examples/expo running the mocked fixture (dev-client, prompt → stream →
  tool → approval → surface → error+retry, light/dark — verified on
  `vendor_v3` emulator)
- **Gate:** same fixture natively on iOS+Android, zero RN message UI.
  Android verified end-to-end; iOS compiles via macOS CI (xcodebuild sim).

## Phase 5 — Web → PR 7

- [x] `aiux-wasm` — wasm-bindgen surface over core (`scripts/build-wasm.mjs`
      → `bindings/wasm/pkg/` → vendored as aiux-core `./wasm` export)
- [x] `@beyond-digital/aiux-core` (JS session wrapper + subscriptions)
- [x] `@beyond-digital/aiux-web` React DOM renderer (fullscreen + embedded modes)
      — `AIConversation`, all 13 part types, all 26 surface primitives, ARIA
      + keyboard/feed pattern, theme roles → scoped CSS vars (light/dark)
- [x] Web adapter + examples/web fixture playback — `createEventDriver`
      (EventBuffer → dispatchBatch); Vite app replays every fixture with a
      live `serialize() === expected` conformance badge
- **Gate:** same protocol fixture runs through iOS, Android, Expo and web.
      Web side verified: `renderers/web/test/conformance.test.ts` replays all
      21 fixtures through the real wasm core — byte-identical serialize().

## Phase 6 — Surface DSL + artifacts expansion → PR 8

- [x] forms, tables, keyValue, lists
- [x] artifact preview + artifact workspace contract
- [x] actions + validation
- [x] custom node registration contract
- **Gate:** one structured tool result renders semantically on every completed
  renderer from the same Surface payload.

## Phase 7 — Flutter → PR 9

- [x] narrow C ABI over Rust core (`aiux-capi` staticlib/cdylib —
  `bindings/dart/capi`, opaque handle + JSON strings + explicit free fns)
- [x] Dart FFI wrapper (`aiux_ffi` — `bindings/dart`; handwritten `dart:ffi`
  per ADR 0005, decision documented in `bindings/dart/README.md`)
- [x] Flutter renderer + fixture app (`beyond_aiux` — `renderers/flutter`;
  `examples/flutter` mocked-agent demo + fixture gallery)
- **Gate:** conformance scenario passes without platform-view dependency —
  all 22 fixtures replay through the C ABI byte-identical to
  `conformance/expected/` (`bindings/dart` `dart test`); widget tests render
  via the real FFI backend (`renderers/flutter` `flutter test`).

## Phase 8 — Production/release hardening → PR 12

- [x] benchmarks (first render, 1k-msg restore, stream throughput, 100-ev
  batch, surface render, memory) — `benches/` + checked-in `BASELINE.md`
- [x] large conversation tests + accessibility checks + golden tests —
  `core/rust/tests/tests/large_conversation.rs` (1k msgs, idempotent replay,
  reversed chunks, 5k deltas); `docs/renderers/accessibility.md` checklists
  (manual cells open for DoD pass); web DOM goldens in CI, Flutter goldens
  as `flutter-goldens` artifact job
- [x] compatibility matrix + migration docs + package docs —
  `docs/integration/compatibility-matrix.md`, `migration.md`,
  `compatibility-policy.md`, full §24 doc set under `docs/`
- [x] release notes automation + dependency audit — `tools/release-notes.mjs`
  + `docs/integration/dependency-audit.md` (cargo clean; pnpm 4 fixed,
  2 documented Expo transitives; gradle inventory + OWASP path noted)
- [x] tag `v0.1.0` internal release via `release.yml` — cut at `1d77f34`;
  draft preserved immutable by design (superseded by installable v0.1.1)
- [x] `release.yml` real pipeline bodies (bindings gen, XCFramework, AARs,
  wasm, JS package builds, checksums, draft GitHub Release)
- **Gate:** v0.1 DoD (plan §26) — one Expo app installs AIUX, renders
  `<AIConversation/>`, demo conversation covers streaming/markdown/code/
  tool/progress/approval/surface/context/error+retry/light+dark.

## Parking lot (explicitly out of v0.1 per plan §15)

Flutter, full web artifact workspace, voice, video, complex charts, 100 DSL
components, native networking stack, provider SDKs, public registry publishing.

## OSS installable release amendment (0.1.1)

- [x] Owner approved MIT and npm scope `@beyond-digital`.
- [x] Compiled JS exports, ESM import resolution and package allowlist; scaffold
  GraphQL and plain RN remain private.
- [x] Executable metadata/tarball gates and isolated consumer validation scripts.
- [x] Native distribution assembly and npm trusted-publishing workflow prepared.
- [x] Exact candidate commit passed all CI + distribution consumer builds
  (tag `v0.1.1` @ `8da587d`; Clean Expo consumer ubuntu+macOS green).
- [x] Manual native accessibility/device sign-off — owner reported iOS/Android
  simulator accessibility testing on 2026-10-03 (recorded with evidence limits;
  physical devices + Flutter + specific screen readers still unverified).
- [x] npm account authenticated — first publication ran granular-token
  (`auth_mode=token`); per-package OIDC trusted-publisher migration path
  documented in `docs/integration/publishing-setup.md`.
- [x] Reviewed PR merged, immutable 0.1.1 tag built, registry packages published
  and independently installed; GitHub release published — all eight
  `@beyond-digital` packages live on npm `latest` @ `0.1.1`.
- [x] Consolidated `release-manifest.json` inventory asset + prerelease-aware
  tag validation (`vX.Y.Z-<suffix>` → npm `next` + GitHub prerelease) — #31.
- [x] `0.2.0-rc.1` version surface unified across all manifests (root + 8
  packages, Cargo workspace + members, Dart/Flutter pubspecs, Gradle/Maven
  coordinates); `release-check.mjs` enforces tag == `v<version>`.
- [x] CI lane gating — `tools/ci-changes.mjs` diff-detector + `detect` job so
  pushes/PRs only run the lanes their files touch (docs-only = ~5s instead of
  the full 11-job fleet; unresolvable diffs still run everything).
- [x] Tag `v0.2.0-rc.1` → release pipeline → npm `next` + GitHub prerelease —
  all 8 `@beyond-digital/*` live on `@next` (0.2.0-rc.1), `latest` still 0.1.1;
  prerelease published with 28 assets + `release-manifest.json`/`SHA256SUMS`.
- [ ] pub.dev/crates.io registry releases and mobile Flutter native payloads.

## Docs expansion + live captures (Oct 2026 session)

- [x] docs/README.md documentation hub — index over install → quickstart →
  per-package API → guides → ops + live-capture media table
- [x] docs/api/ — source-verified per-package references:
  session-contract, js-core, web, expo, swiftui, compose, flutter,
  transports-adapters
- [x] docs/guides/ — dispatch-semantics, actions, theming, composer-toolbar,
  surfaces, persistence, connecting-a-model, testing
- [x] docs/troubleshooting.md — dispatch/web/expo/native/sim failure atlas
- [x] getting-started/quickstart.md — per-platform end-to-end quickstarts
- [x] docs/assets/ screenshots + videos captured live on iOS sim +
  Android emulator — iOS captures done (conversation,
  approval, surface, error-retry, dark + full-flow video); Android
  captures done on KVM-enabled Linux box (same 5 frames + demo video)

## AI Elements libraries (0.3.0, Nov 2026)

Design: `docs/superpowers/specs/2026-11-28-ai-elements-design.md`. Merged PR:
https://github.com/Beyon-Digital/AIUX/pull/35

- [x] Protocol 0.2: eight element part kinds, run usage, attachment state
  (ADR 0008)
- [x] Shared contract: tokens, `design/elements/SPEC.md`, fixtures, actions
- [x] 21 elements and primitives on web (shadcn), SwiftUI (`AIUXElements`) and
  Compose (`compose-elements`) with galleries (ADR 0009)
- [x] `AIConversation` rebuilt on the elements for web, SwiftUI and Compose
- [x] Expo per-element views and full conversation on iOS, Android and web
- [x] CI and release wiring, element docs and 0.3 migration notes
- [x] First CI run on the draft PR (18 checks passed on the first push)
- [x] Default collapsible motion on web, SwiftUI and Compose; Liquid Glass
  chat composer on iOS 26+
- [x] Usage guides per element, cross-cutting guides, generated API reference
  with compile-checked examples
- [ ] Expo: React Native height trails native collapsible motion by 1-3 frames
- [ ] iOS glass composer and motion not checked on iOS 18-25, with an older
  Xcode, with VoiceOver or with Reduce Motion
- [x] `0.3.0` version surface unified across all manifests; install docs and
  release notes updated
- [ ] Tag `v0.3.0` → release pipeline → npm `latest` + GitHub release
- [ ] Physical devices, iPad, iOS 18 runtime, VoiceOver and TalkBack passes
- [ ] Android: scroll gesture made at the instant of Send can lose the
  scroll-to-end button
- [ ] iOS: a stray character can show behind the composer placeholder after very
  fast input then Send
- [x] Native live demo apps for iOS and Android sharing one scripted scenario
- [x] Stopped replies stop spinning; Android chat citations show labels
- [ ] Android: stopping mid-link leaves the raw markdown visible
- [ ] Legacy web `AIApproval` view still omits tool input; attachment, avatar
  and surface images still load automatically
- [ ] Long transcripts: the SwiftUI scroller is not lazy; page long histories
- [ ] Expo web composer toolbar supports only `attach`
- [ ] Flutter: renders the new part kinds as unsupported
