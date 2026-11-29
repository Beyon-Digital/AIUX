# AIUX

A reusable, framework-independent AI interaction platform — the default UX
foundation for Beyondigital AI applications.

One protocol, one Rust state engine, one semantic surface schema — rendered
natively by SwiftUI, Jetpack Compose, React DOM, and Flutter, and bridged into
Expo/React Native behind a single native boundary.

```
Host transport → AIUXEvent[] → Rust Core → AIUXSnapshot → Renderer
```

## Layout

| Path | Contents |
|------|----------|
| `protocol/` | Versioned AIUX Protocol schemas, fixtures, docs |
| `core/rust/` | Rust workspace: protocol, reducer, session, tools, approvals, artifacts, surfaces, persistence |
| `bindings/` | UniFFI (swift/kotlin), WASM (js), C ABI (dart) |
| `renderers/` | `swiftui`, `compose`, `web`, `flutter` |
| `bridges/` | `expo` (`@beyond-digital/aiux-expo`), `react-native` |
| `transports/` | Host-side transport helpers per language |
| `adapters/` | Wire adapters (ai-sdk, sse, websocket, graphql) |
| `examples/` | Example app per renderer/bridge |
| `conformance/` | Canonical fixtures + expected states + harness |
| `docs/` | Architecture, protocol, renderer, integration docs + ADRs |

## Docs

- **Documentation hub:** [docs/README.md](docs/README.md) — install → quickstart → per-package API → theming/actions/surfaces → model integration, plus live simulator captures.
- **Quickstart:** [docs/getting-started/quickstart.md](docs/getting-started/quickstart.md)
- **API reference:** [docs/api/](docs/api/) (per-package, source-verified) · [docs/protocol/api-reference.md](docs/protocol/api-reference.md) (wire schemas)
- **Plan of record:** [docs/PLAN.md](docs/PLAN.md) · **Tracker:** [TASKS.md](TASKS.md) · **Decisions:** [docs/adr/](docs/adr/)

## Element libraries

Native and web element libraries for AI interfaces (chat, messages, tools,
reasoning, plans, terminals, and more) ship for web, SwiftUI, Compose and Expo.
See the [element overview](docs/elements/README.md). The element libraries have
not been run on physical devices or checked with screen readers.

## Install and availability

See [consumer installation](docs/integration/install.md) for versioned commands,
native prerequisites, and the availability of each client. The existing v0.1.0
draft is not a registry release. The current stable release is 0.3.0, published through the gated release workflow.

## Build from source

```bash
cargo test --workspace        # Rust core
pnpm install && pnpm build    # JS packages
./gradlew build               # Kotlin/Android modules
swift build                   # inside renderers/swiftui (macOS)
```

## License

[MIT](LICENSE).
