# Compose element pattern (copy `elements/AIETool.kt`)

Read first: the element's entry in `SPEC.md`, its model in `model/AIEElementData.kt`,
`design/actions.json`, `design/fixtures/elements/<id>.json`.

Files, under `renderers/compose-elements/src/`: `main/kotlin/aiux/elements/elements/AIE<Name>.kt`
(package `aiux.elements.elements`) and `test/kotlin/aiux/elements/AIE<Name>Test.kt`.

## Shape, in order
1. Pure `aie<Name>Presentation(data)` for derived titles and status, plus small `internal` helpers.
2. Slot composables (`AIETool`, `AIEToolContent`...): plain values, `modifier` on those that own a layout.
3. `AIE<Name>View(data, onEvent: AIEEventHandler = {}, modifier)` only wires data into slots.

## Imports
- `foundation.{AIEEvent, AIEEventHandler}`, `model.AIE<Name>Data`, `icons.AIEIconName`.
- `primitives.*` (trace, item, button, spinner, haptic), `code.AIECodeBlock`, `theme.{AIE, AIESpace, AIEType}`.

## State and events
- Open state: `AIETraceCollapsible(automaticOpen = ...)` already applies `userChoice ?: automatic`.
- Wrap the view body in `key(data.id)`; use `rememberSaveable` for pressed or draft state.
- Events: only `onEvent(AIEEvent.of(action, "key" to value))`, exactly as in `actions.json`.
- One-shot actions: a small `@Stable` latch class with a `Saver`; take side effects as lambdas.
- Haptics: `aiePerformConfirmHaptic(LocalView.current)`.

## Tests (plain JVM: no composable rendering, so keep logic out of composables)
- `AIEFixtures.load("<id>", XData.serializer())`; an `expected` table keyed by case name, plus
  one test that its keys equal the fixture names. Assert exact events and saver round trips.
- Run: `./gradlew :renderers:compose-elements:testDebugUnitTest -q` (JDK 17, `ANDROID_HOME` set).

## Pitfalls
- Output is present when not null and not `JsonNull`; `0`, `""` and `false` are real output.
- `when` on enums has no `else`; unknown wire values already decode to the model default.
- `AIETraceCollapsible` content is already a gap-8 column and is not composed while closed.
- No hard-coded colours or off-scale sizes; name SPEC-only sizes as a commented `private val`.
