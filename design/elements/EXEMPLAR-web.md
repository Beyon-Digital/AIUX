# Web element pattern (copy `renderers/web/src/elements/tool.tsx`)

Read first: the element's entry in `SPEC.md`, its type in `adapters/shared/src/elements.ts`,
`design/actions.json`, `design/fixtures/elements/<id>.json`.

Files: `src/elements/<id>.tsx`, `test/elements/<id>.test.tsx`, `export * from "./<id>.jsx";` in `index.ts`.

## Shape, in order
1. Pure `get<Name>Presentation(data)` for derived titles and status. No JSX, no state.
2. Slot components (`Tool`, `ToolHeader`, `ToolContent`...): spread native props, merge `className`
   with `cn`, share root settings through context. The root gets `cn("aie", className)`.
3. `<Name>View({ data, onEvent, className }: ElementViewProps<T>)` only wires data into slots.

## Imports
- Types: `import type { XData } from "@beyond-digital/aiux-protocol-types/elements";`
- `emit, type ElementViewProps` from `./shared.js`; `cn` from `../lib/utils.js`.
- Primitives from `../components/ui/<name>.js`; markdown is `Response` from `./markdown.jsx`.
- Relative imports end in `.js` (`.jsx` for `markdown` and elements). Icons: `lucide-react`.

## Behaviour
- Open state: `userChoice ?? autoOpen` (`useState<boolean>()`), `onOpenChange={setUserChoice}`.
- Key local state (open choice, pressed, draft) by `data.id` so it resets for a new item.
- Events: only `emit(onEvent, action, payload)`, with names and keys exactly as in `actions.json`.
- Handle every state in the type, with a `default` branch for unknown values.

## Tests
- `loadFixture<XData>("<id>")` from `./fixtures.js`; an `expected` table keyed by case name, plus
  one test that its keys equal the fixture case names; `it.each(cases)` renders each one.
- Assert titles, `data-status` on `[data-slot="trace-line"]`, `aria-expanded`, root classes,
  exact `onEvent.mock.calls`, and that the reader's toggle survives `rerender`.
- Run in `renderers/web`: `npm run typecheck && npx vitest run test/elements`.
  Do not run the golden test; it rewrites snapshots.

## Pitfalls
- `exactOptionalPropertyTypes`: spread `{...(status ? { status } : {})}`, never pass `undefined`
  to a vendored prop. Declare your own optional props as `?: T | undefined`.
- Test presence with `!== undefined && !== null`; `0`, `""` and `false` are real output.
- Highlighting splits text into spans: use `toHaveTextContent` on the block, not `getByText`.
- A custom `aria-label` on `CodeBlockCopyButton` also replaces its "Copied" label (still announced).
- Do not edit vendored `components/ui`, hard-code colours, or animate height.
