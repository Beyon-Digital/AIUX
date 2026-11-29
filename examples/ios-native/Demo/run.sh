#!/usr/bin/env bash
# Build the AIUX Demo app and run it on an iOS simulator.
#
#   bash examples/ios-native/Demo/run.sh [options] [-- launch arguments]
#
#   --simulator <name|udid>  simulator to use (default: a booted iPhone, else
#                            the first available one)
#   --core simulator|device  only build the Rust core for Xcode, then stop
#
# Launch arguments reach the app, e.g. `-- -tab elements` or `-- -autoplay 1`.
# Requires macOS, Xcode with an iOS simulator runtime, and the Rust toolchain.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/../../.." && pwd)"
BUNDLE_ID="in.beyondigital.aiux.demo"

SIMULATOR="${SIMULATOR:-}"
CORE_ONLY=""
APP_ARGS=()
while [ $# -gt 0 ]; do
    case "$1" in
        --simulator) SIMULATOR="${2:?--simulator needs a name or UDID}"; shift 2 ;;
        --core) CORE_ONLY="${2:?--core needs simulator or device}"; shift 2 ;;
        --) shift; APP_ARGS=("$@"); break ;;
        -h|--help) sed -n '2,12p' "${BASH_SOURCE[0]}"; exit 0 ;;
        *) echo "error: unknown option $1" >&2; exit 1 ;;
    esac
done

simulator_target() {
    if [ "$(uname -m)" = "arm64" ]; then echo aarch64-apple-ios-sim; else echo x86_64-apple-ios; fi
}

# The Swift bindings, then the static library for one SDK, staged on its own so
# the linker cannot pick the dylib that cargo leaves beside it.
build_core() {
    local sdk="$1" target="$2"
    bash "$ROOT/bindings/swift/generate.sh"
    rustup target add "$target"
    (cd "$ROOT" && IPHONEOS_DEPLOYMENT_TARGET=18.0 cargo build -p aiux-uniffi --release --target "$target")
    mkdir -p "$HERE/build/core/$sdk"
    cp "${CARGO_TARGET_DIR:-$ROOT/target}/$target/release/libaiux_uniffi.a" "$HERE/build/core/$sdk/"
}

case "$CORE_ONLY" in
    "") ;;
    simulator) build_core iphonesimulator "$(simulator_target)"; exit 0 ;;
    device) build_core iphoneos aarch64-apple-ios; exit 0 ;;
    *) echo "error: --core takes simulator or device" >&2; exit 1 ;;
esac

# The UDID of the requested, booted or first available simulator.
find_simulator() {
    xcrun simctl list devices available | awk -v want="$SIMULATOR" '
        /^-- / { ios = ($2 == "iOS") }
        ios && match($0, /\([0-9A-F-]{36}\)/) {
            udid = substr($0, RSTART + 1, RLENGTH - 2)
            name = substr($0, 1, RSTART - 2); sub(/^ +/, "", name)
            if (want != "") { if (want == udid || want == name) chosen = udid }
            else if (name ~ /^iPhone/) {
                if ($0 ~ /\(Booted\)/) booted = udid
                if (first == "") first = udid
            }
        }
        END { print (chosen != "" ? chosen : (booted != "" ? booted : first)) }'
}

UDID="$(find_simulator)"
[ -n "$UDID" ] || { echo "error: no matching iOS simulator (see xcrun simctl list devices)" >&2; exit 1; }

build_core iphonesimulator "$(simulator_target)"

# Boots the device if needed and waits until it is ready.
xcrun simctl bootstatus "$UDID" -b >/dev/null

xcodebuild \
    -project "$HERE/AIUXDemo.xcodeproj" \
    -scheme AIUXDemo \
    -configuration Debug \
    -destination "platform=iOS Simulator,id=$UDID" \
    -derivedDataPath "$HERE/build/DerivedData" \
    -quiet \
    build

xcrun simctl install "$UDID" "$HERE/build/DerivedData/Build/Products/Debug-iphonesimulator/AIUXDemo.app"
# Shows the simulator window; the app runs either way.
open -a Simulator --args -CurrentDeviceUDID "$UDID" 2>/dev/null || true
xcrun simctl launch --terminate-running-process "$UDID" "$BUNDLE_ID" ${APP_ARGS[@]+"${APP_ARGS[@]}"}
echo "AIUX Demo is running on simulator $UDID"
