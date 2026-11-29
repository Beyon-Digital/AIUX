#!/usr/bin/env bash
# Package the dynamic AIUXCoreFFI.xcframework that the Expo package ships on iOS.
#
#   bash bindings/swift/package-xcframework.sh           # first: FFI header
#   bash bindings/swift/package-xcframework-dynamic.sh
#
# Statically linked, the Rust core adds `_rust_eh_personality` to the app
# binary. Compact unwind encodes at most three personality routines per binary,
# so an app that already has the Swift, Objective-C and C++ ones (React Native
# built from source) fails to link. A dynamic framework keeps the Rust routine
# inside its own binary. The Swift package distribution stays static.
#
# Writes build/xcframework-dynamic/AIUXCoreFFI.xcframework holding
# AIUXCoreFFI.framework for iOS device and simulator, so the generated Swift's
# `import AIUXCoreFFI` resolves to the framework module. The two names must
# match: CocoaPods links and embeds `<xcframework name>.framework`.
#
# Each framework carries PrivacyInfo.xcprivacy. Packaging fails if the binary
# imports a required-reason API that the manifest does not cover. The device
# dSYM is written to AIUXCoreFFI.dSYMs/ beside the XCFramework, where CocoaPods
# looks for it.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
cd "$ROOT"

[ "$(uname -s)" = "Darwin" ] || { echo "error: XCFramework packaging requires macOS" >&2; exit 1; }

NAME=AIUXCoreFFI
# Keep in step with `s.platforms` in bridges/expo/ios/AIUXExpo.podspec.
MIN_IOS=18.0

TARGETS=(
    aarch64-apple-ios
    aarch64-apple-ios-sim
    x86_64-apple-ios
)
# The same opt-in filter as package-xcframework.sh; non-iOS targets are ignored.
if [ -n "${AIUX_APPLE_TARGETS:-}" ]; then
    read -r -a REQUESTED <<<"$AIUX_APPLE_TARGETS"
    TARGETS=()
    for t in "${REQUESTED[@]}"; do
        case "$t" in *-apple-ios | *-apple-ios-sim) TARGETS+=("$t") ;; esac
    done
    [ "${#TARGETS[@]}" -gt 0 ] || { echo "error: AIUX_APPLE_TARGETS has no iOS target" >&2; exit 1; }
fi

STATIC_INCLUDE="$HERE/build/xcframework/include"
[ -f "$STATIC_INCLUDE/$NAME.h" ] || {
    echo "error: $STATIC_INCLUDE/$NAME.h not found; run package-xcframework.sh first" >&2
    exit 1
}

# A separate target directory: the deployment target and install name below must
# not leak into (or force rebuilds of) the static libraries.
TARGET_DIR="$ROOT/target/ios-dynamic"
rustup target add "${TARGETS[@]}"
for t in "${TARGETS[@]}"; do
    # Line tables only: enough to symbolicate a crash. They end up in the dSYM.
    IPHONEOS_DEPLOYMENT_TARGET="$MIN_IOS" CARGO_PROFILE_RELEASE_DEBUG=line-tables-only \
        cargo rustc -p aiux-uniffi --lib --release \
        --target "$t" --target-dir "$TARGET_DIR" --crate-type cdylib -- \
        -C "link-arg=-Wl,-install_name,@rpath/$NAME.framework/$NAME"
done

OUT="$HERE/build/xcframework-dynamic"
rm -rf "$OUT"
mkdir -p "$OUT/slices"

# CFBundleShortVersionString allows only numbers, so drop any prerelease suffix.
VERSION="$(sed -n 's/^version = "\(.*\)"$/\1/p' "$ROOT/Cargo.toml" | head -n 1)"
VERSION="${VERSION%%-*}"
[ -n "$VERSION" ] || { echo "error: no workspace version in Cargo.toml" >&2; exit 1; }

built() {
    local t
    for t in "${TARGETS[@]}"; do [ "$t" = "$1" ] && return 0; done
    return 1
}

# Apple's required-reason APIs (C symbols), by category. PrivacyInfo.xcprivacy
# declares file timestamps for `fstat`; anything else needs a new declaration.
FILE_TIMESTAMP='stat|fstat|fstatat|lstat|getattrlist|getattrlistbulk|fgetattrlist|getattrlistat'
BOOT_TIME='mach_absolute_time'
DISK_SPACE='statfs|statvfs|fstatfs|fstatvfs'
check_required_reasons() {
    local imported uncovered
    imported="$(xcrun nm -u -arch all "$1" | sed -n 's/^_\([A-Za-z0-9_]*\)\(\$INODE64\)\{0,1\}$/\1/p' | sort -u)"
    uncovered="$(grep -Ex "$BOOT_TIME|$DISK_SPACE|$FILE_TIMESTAMP" <<<"$imported" | grep -vx fstat || true)"
    [ -z "$uncovered" ] || {
        echo "error: undeclared required-reason imports in $1:" $uncovered >&2
        echo "       update bindings/swift/PrivacyInfo.xcprivacy and this check" >&2
        exit 1
    }
}

FRAMEWORKS=()
# framework_slice <directory> <CFBundleSupportedPlatforms value> <rust target>...
framework_slice() {
    local slice="$1" platform="$2" t
    shift 2
    local inputs=()
    for t in "$@"; do
        if built "$t"; then inputs+=("$TARGET_DIR/$t/release/libaiux_uniffi.dylib"); fi
    done
    [ "${#inputs[@]}" -gt 0 ] || return 0

    local framework="$OUT/slices/$slice/$NAME.framework"
    mkdir -p "$framework/Headers" "$framework/Modules"
    lipo -create "${inputs[@]}" -output "$framework/$NAME"
    check_required_reasons "$framework/$NAME"
    # Simulator crashes are not uploaded, so only the device needs a dSYM.
    if [ "$platform" = iPhoneOS ]; then
        xcrun dsymutil "$framework/$NAME" -o "$OUT/$NAME.dSYMs/$NAME.framework.dSYM"
    fi
    # The debug map points at build paths; the dSYM has what it pointed to.
    xcrun strip -S "$framework/$NAME"
    cp "$HERE/PrivacyInfo.xcprivacy" "$framework/PrivacyInfo.xcprivacy"
    plutil -lint -s "$framework/PrivacyInfo.xcprivacy"
    cp "$STATIC_INCLUDE/$NAME.h" "$framework/Headers/$NAME.h"
    sed 's/^module /framework module /' "$STATIC_INCLUDE/module.modulemap" \
        >"$framework/Modules/module.modulemap"
    cat >"$framework/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>$NAME</string>
    <key>CFBundleIdentifier</key>
    <string>in.beyondigital.aiux.$NAME</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>$NAME</string>
    <key>CFBundlePackageType</key>
    <string>FMWK</string>
    <key>CFBundleShortVersionString</key>
    <string>$VERSION</string>
    <key>CFBundleSupportedPlatforms</key>
    <array>
        <string>$platform</string>
    </array>
    <key>CFBundleVersion</key>
    <string>$VERSION</string>
    <key>MinimumOSVersion</key>
    <string>$MIN_IOS</string>
</dict>
</plist>
PLIST
    plutil -lint -s "$framework/Info.plist"
    FRAMEWORKS+=(-framework "$framework")
}

framework_slice ios iPhoneOS aarch64-apple-ios
framework_slice iossim iPhoneSimulator x86_64-apple-ios aarch64-apple-ios-sim

xcodebuild -create-xcframework "${FRAMEWORKS[@]}" -output "$OUT/$NAME.xcframework"

rm -rf "$OUT/slices"
echo "Wrote $OUT/$NAME.xcframework (dynamic, iOS) and $NAME.dSYMs/ if a device slice was built"
