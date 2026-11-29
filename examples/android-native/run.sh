#!/usr/bin/env bash
# Build the AIUX Demo app, start an emulator with a window if none is running,
# install the app and launch it.
#
#   examples/android-native/run.sh [--tab live|elements] [--autoplay]
#
# --tab picks the bottom-navigation tab on launch; --autoplay starts the first
# scripted turn as soon as the intro has played.
#
# Environment (all optional):
#   ANDROID_HOME      default $HOME/Library/Android/sdk
#   ANDROID_NDK_HOME  default: newest NDK under $ANDROID_HOME/ndk
#   JAVA_HOME         default /opt/homebrew/opt/openjdk@17
#   AIUX_AVD          emulator name; default the first Medium_Phone* AVD
#   AIUX_ANDROID_ABIS Rust core ABIs for the app; default arm64-v8a
#
# The Rust core is built by the Gradle build (bindings/kotlin/generate.sh, run
# through the generateUniffiBindings task) for AIUX_ANDROID_ABIS.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
cd "$ROOT"

TAB="live"
AUTOPLAY="false"
while [ $# -gt 0 ]; do
    case "$1" in
        --tab)
            [ $# -ge 2 ] || { echo "error: --tab needs live or elements" >&2; exit 2; }
            TAB="$2"
            shift 2
            ;;
        --autoplay)
            AUTOPLAY="true"
            shift
            ;;
        -h|--help)
            sed -n '2,12p' "$0"
            exit 0
            ;;
        *)
            echo "error: unknown argument: $1" >&2
            exit 2
            ;;
    esac
done
case "$TAB" in
    live|elements) ;;
    *) echo "error: --tab must be live or elements" >&2; exit 2 ;;
esac

ANDROID_HOME="${ANDROID_HOME:-$HOME/Library/Android/sdk}"
export ANDROID_HOME
export JAVA_HOME="${JAVA_HOME:-/opt/homebrew/opt/openjdk@17}"
export AIUX_ANDROID_ABIS="${AIUX_ANDROID_ABIS:-arm64-v8a}"
export AIUX_SKIP_HOST_DEBUG=1
if [ -z "${ANDROID_NDK_HOME:-}" ] && [ -d "$ANDROID_HOME/ndk" ]; then
    ANDROID_NDK_HOME="$(ls -d "$ANDROID_HOME"/ndk/* | sort -V | tail -1)"
fi
export ANDROID_NDK_HOME="${ANDROID_NDK_HOME:-}"

ADB="$ANDROID_HOME/platform-tools/adb"
EMULATOR="$ANDROID_HOME/emulator/emulator"
LOG_DIR="${TMPDIR:-/tmp}/aiux-demo"
mkdir -p "$LOG_DIR"

echo "==> Building the app and the Rust core ($AIUX_ANDROID_ABIS)"
./gradlew --console=plain :examples:android-native:assembleDebug

APK="$HERE/build/outputs/apk/debug/android-native-debug.apk"
[ -f "$APK" ] || { echo "error: APK not found at $APK" >&2; exit 1; }

running_serial() {
    "$ADB" devices | awk '$1 ~ /^emulator-/ && $2 == "device" { print $1; exit }'
}

SERIAL="$(running_serial || true)"
if [ -z "$SERIAL" ]; then
    AVD="${AIUX_AVD:-}"
    if [ -z "$AVD" ]; then
        AVD="$("$EMULATOR" -list-avds | grep '^Medium_Phone' | head -1 || true)"
    fi
    [ -n "$AVD" ] || { echo "error: no Medium_Phone AVD found; set AIUX_AVD" >&2; exit 1; }
    echo "==> Starting emulator $AVD with a window"
    # No -no-window: the demo is meant to be watched.
    nohup "$EMULATOR" -avd "$AVD" -netdelay none -netspeed full \
        >"$LOG_DIR/emulator.log" 2>&1 &
    disown || true

    "$ADB" wait-for-device
    SERIAL="$(running_serial || true)"
    for _ in $(seq 1 120); do
        if [ "$("$ADB" -s "$SERIAL" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = "1" ]; then
            break
        fi
        sleep 2
    done
fi
echo "==> Using $SERIAL"

echo "==> Installing"
"$ADB" -s "$SERIAL" install -r "$APK" >/dev/null

echo "==> Launching (tab=$TAB, autoplay=$AUTOPLAY)"
LAUNCH_ARGS=(shell am start -n aiux.example/.MainActivity --es tab "$TAB")
if [ "$AUTOPLAY" = "true" ]; then
    LAUNCH_ARGS+=(--ez autoplay true)
fi
"$ADB" -s "$SERIAL" "${LAUNCH_ARGS[@]}" >/dev/null
echo "Launched AIUX Demo on $SERIAL"
