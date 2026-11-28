# Native iOS examples

| Path | What it is |
|---|---|
| `Demo/` | **AIUX Demo**, the app for viewing the UI live. |
| `Gallery/` | The element gallery on its own, with no Rust build needed. |
| `Sources/AIUXExampleApp` | The library behind the examples: the UniFFI adapter, the demo script player and the mocked scenario. |
| `Sources/AIUXExample` | `swift run AIUXExample`, the mocked scenario played headlessly. |

## AIUX Demo

An iOS 18 app that links the real Rust core and the SwiftUI renderer.

- **Live** plays [`design/fixtures/demo/scenario.json`](../../design/fixtures/demo/README.md)
  through the core into `AIConversation`. Press a suggestion or type anything,
  approve or deny the tool call, stop a run, restore the checkpoint, or restart
  from the toolbar. Actions the demo does not answer itself are shown briefly at
  the top with their payload.
- **Elements** is every element with its fixture cases, from the same sources as
  the gallery.
- **Settings** sets the appearance, collapsible motion, and a glass or solid
  composer (glass needs iOS 26).

### Run it on a simulator

Needs macOS, Xcode with an iOS simulator runtime, and the Rust toolchain.

```sh
bash examples/ios-native/Demo/run.sh
```

The script generates the Swift bindings, builds the core for the simulator,
builds the app, boots a simulator, then installs and launches the app. It uses a
booted iPhone when there is one; pick another with `--simulator "<name or UDID>"`.

Launch arguments go after `--`:

| Argument | Effect |
|---|---|
| `-tab live\|elements\|settings` | Opens that tab. |
| `-autoplay 1` | Sends the first suggestion after the intro. |
| `-appearance system\|light\|dark` | Sets the appearance for this launch. |
| `-motion 0\|1` | Turns collapsible motion off or on for this launch. |
| `-composerStyle automatic\|solid` | Sets the composer for this launch. |
| `-element <id>`, `-case "<name>"` | With `-tab elements`, opens one element. |

```sh
bash examples/ios-native/Demo/run.sh -- -tab live -autoplay 1
```

A setting given as a launch argument cannot be changed in the app until the next
launch without it.

### Open it in Xcode

The Rust core is built outside Xcode, so build it once first, and again after
changing anything under `core/` or `bindings/`:

```sh
bash examples/ios-native/Demo/run.sh --core simulator
open examples/ios-native/Demo/AIUXDemo.xcodeproj
```

Choose the `AIUXDemo` scheme and a simulator, then Run. The linker may warn that
`Sources/AIUXCoreFFI/lib` is not found; the app links the library the script
staged under `Demo/build/core/`.

`scenario.json` is bundled from `design/fixtures/demo/`, so edits to it need only
a rebuild of the app. A bundle without it plays a short stand-in script.

### Run it on a device

```sh
bash examples/ios-native/Demo/run.sh --core device
open examples/ios-native/Demo/AIUXDemo.xcodeproj
```

In the `AIUXDemo` target under Signing & Capabilities, choose your team (signing
is automatic and the project names none). If the bundle id
`in.beyondigital.aiux.demo` is not available to your team, change it, and leave
that change and the team out of commits. Then select the device and Run.

## Tests

```sh
bash bindings/swift/generate.sh
cd examples/ios-native && swift test
```

`ScriptPlayerTests` covers turn selection, `{n}` and `{prompt}` substitution,
streaming, both approval branches, cancel, retry and restore, and plays every
path of the repository script through the core.
