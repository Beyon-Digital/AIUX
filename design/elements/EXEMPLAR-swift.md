# SwiftUI element pattern (copy `Elements/AIETool.swift`)

Read first: the element's entry in `SPEC.md`, its model in `Models/`, `design/actions.json`,
`design/fixtures/elements/<id>.json`, the web twin `renderers/web/src/elements/<id>.tsx`.

Files, under `renderers/swiftui/`: `Sources/AIUXElements/Elements/AIE<Name>.swift` and
`Tests/AIUXElementsTests/AIE<Name>Tests.swift`.

## Shape, in order
1. Pure `public struct AIE<Name>Presentation { init(data:) }` for derived titles and status.
2. Public slot views (`AIETool`, `AIEToolInput`, `AIEToolApproval`): plain values and closures.
3. `public struct AIE<Name>View(data:onEvent: AIEEventHandler = { _ in })` only wires data to slots.

## Imports
`import SwiftUI` only. Reuse `AIETraceLine`, `AIETraceCollapsible`, `AIEItem`, `.aie(...)` buttons,
`AIESpinner`, `AIECodeBlock`; `AIESpace`, `AIESize`, `AIEMotion`, `@AIEColors`, `.aieText`.

## State and events
- Open state: `AIETraceCollapsible(automaticOpen:)` already applies `userChoice ?? automatic`.
- Key state to the call: the view applies `.id(data.id)` to a private subview that owns `@State`.
- One-shot actions: a pure public struct whose `mutating` method returns the `AIEEvent?` once.
- Events: `onEvent(AIEEvent(action, ["key": .string(value)]))`, exactly as in `actions.json`.
- Haptics: `.aieConfirmHaptic` / `.aieSendHaptic` on a view that survives the state change.

## Tests (Swift Testing; keep logic out of view bodies)
- `AIEFixtures.cases("<id>", of: AIE<Name>Data.self)` or `.data("<id>", "case name", of:)`.
- An `expected` table keyed by case name, plus a test that its keys equal the fixture names.
- Assert exact events; render every case with `ImageRenderer`. AppKit-only checks: `#if os(macOS)`.
- `swift test --package-path renderers/swiftui --filter AIE<Name>Tests`, then in `renderers/swiftui`:
  `xcodebuild -scheme AIUXElements -destination 'generic/platform=iOS Simulator' build`.

## Pitfalls
- Sources also compile inside one CocoaPods module (`AIUXExpo`, Swift 5.9) with other targets:
  file and type names, private ones too, are unique and `AIE`-prefixed; never `import AIUXElements`.
- Output is present when not `nil` and not `.null`; `0`, `""` and `false` are real output.
- Switch over wire enums without `default`; unknown values already decode to the first case.
- Collapsible content is already a gap-8 column; do not evaluate costly work in a slot's `init`.
- No hard-coded colours or off-scale sizes; name SPEC-only sizes as a commented `private let`.
