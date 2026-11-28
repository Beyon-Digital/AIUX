# AIUX Demo (Android)

A native demo app for viewing the AIUX UI live. The **Live** tab plays the scripted
conversation in `design/fixtures/demo/scenario.json` through the real Rust core, so the
events you see are the protocol events the renderer receives. The **Elements** tab shows every
element with its fixture cases.

## Run

```sh
examples/android-native/run.sh                   # Live tab
examples/android-native/run.sh --tab elements    # Elements tab
examples/android-native/run.sh --autoplay        # start the first turn on launch
```

`run.sh` builds the app (Gradle also builds the Rust core for `AIUX_ANDROID_ABIS`, default
`arm64-v8a`), starts the `Medium_Phone` AVD with a window if no emulator is running, installs
the debug APK, and launches it. Set `AIUX_AVD` to pick another AVD.

The Gradle command it runs:

```sh
JAVA_HOME=/opt/homebrew/opt/openjdk@17 ANDROID_HOME=$HOME/Library/Android/sdk \
AIUX_ANDROID_ABIS=arm64-v8a AIUX_SKIP_HOST_DEBUG=1 \
./gradlew :examples:android-native:assembleDebug :examples:android-native:testDebugUnitTest
```

## Launch extras

| Extra | Values | Effect |
|---|---|---|
| `tab` (string) | `live`, `elements` | Opens that tab. |
| `autoplay` (boolean) | `true` | Starts the first scripted turn once the intro has played. |

```sh
adb shell am start -n aiux.example/.MainActivity --es tab elements
adb shell am start -n aiux.example/.MainActivity --es tab live --ez autoplay true
```

## Using the Live tab

- Type a message or tap a suggestion. A prompt that matches a turn exactly plays that turn;
  otherwise the next turn in the script plays, wrapping around.
- A turn that asks for approval waits for **Approve** or **Deny**. Both branches are scripted.
- **Stop** (the square button while a run is active) expires a pending approval, cancels the
  run and marks the streaming message as cancelled.
- The refresh icon restarts the session from the intro.
- The line under the top bar shows host actions that the demo does not play itself, for
  example `Host received composer.dictate`. It clears after four seconds.
- The composer stays above the keyboard. Nothing in this app adds IME padding a second time.

The top bar has the fixture catalog (book icon) and display settings (gear icon): appearance
(System, Light, Dark) and motion (On, Off).

## Layout

| Path | Role |
|---|---|
| `src/main/kotlin/aiux/example/demo/` | Pure script layer: parser, turn selection, placeholder substitution, step expansion, runner and event stamper. No Android types. |
| `src/main/kotlin/aiux/example/DemoController.kt` | Drives the runner through `AIUXSessionStore`, stamps and dispatches events, and routes host actions back. |
| `src/main/kotlin/aiux/example/LiveScreen.kt`, `ElementsScreen.kt`, `MainActivity.kt` | Screens, top bar, and settings. |
| `src/test/kotlin/aiux/example/demo/ScriptPlayerTest.kt` | Unit tests for the script layer, including a parse of the shipped `scenario.json`. |
| `build.gradle.kts` | Copies `design/fixtures/demo/scenario.json`, `design/fixtures/elements`, and `conformance/fixtures` into the assets at build time. |

Nothing is duplicated in git. The script and the element fixtures are read from their source
directories at build time. The Elements tab reuses the element gallery's registry
(`examples/android-gallery/src/main/kotlin`, the `galleryElements` list and its fixture loader).
Its `GalleryActivity` is excluded from this build.

## Script format

See `design/fixtures/demo/README.md`. The parser rejects a turn whose `approval.requested` step
is not last, and one that has branches without the approval step (or the reverse). Errors name
the turn and step, so a bad script fails at launch.

## Tests

```sh
./gradlew :examples:android-native:testDebugUnitTest
```
