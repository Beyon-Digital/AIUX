#!/usr/bin/env bash
# Package AIUXCore.xcframework — the Apple distribution artifact.
#
#   bash bindings/swift/package-xcframework.sh
#
# Requires: macOS, Xcode (xcodebuild, lipo), Rust toolchain.
# Cross-compiles the Rust core for iOS device + iOS simulator + macOS (fat
# binaries via lipo), then bundles per-platform slices into
# build/xcframework/AIUXCore.xcframework ready for an SPM binaryTarget.
#
# The xcframework only carries the FFI library + C shim — the generated
# Swift API (`AiuxSession` & co.) is staged next to it at
# build/xcframework/Sources/AIUXCore/AIUXCore.swift for the consumer to
# compile into its app/framework target (see bindings/swift/README.md).
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
cd "$ROOT"

[ "$(uname -s)" = "Darwin" ] || { echo "error: XCFramework packaging requires macOS" >&2; exit 1; }

TARGETS=(
    aarch64-apple-ios
    aarch64-apple-ios-sim
    x86_64-apple-ios
    aarch64-apple-darwin
    x86_64-apple-darwin
)
# Opt-in filter for local builds, e.g. AIUX_APPLE_TARGETS="aarch64-apple-ios-sim".
# Unset builds every slice, which release packaging relies on.
if [ -n "${AIUX_APPLE_TARGETS:-}" ]; then
    read -r -a TARGETS <<<"$AIUX_APPLE_TARGETS"
fi
rustup target add "${TARGETS[@]}"
for t in "${TARGETS[@]}"; do
    cargo build -p aiux-uniffi --release --target "$t"
done

OUT="$HERE/build/xcframework"
rm -rf "$OUT"
mkdir -p "$OUT/lib" "$OUT/include"

built() {
    local t
    for t in "${TARGETS[@]}"; do [ "$t" = "$1" ] && return 0; done
    return 1
}

# Simulator (x86_64 + arm64) and macOS (x86_64 + arm64) ship as fat archives.
# CocoaPods requires every slice to share the same library filename — keep
# libaiux_uniffi.a under per-slice dirs instead of suffixing the name.
SLICES=()
fat_slice() {
    local name="$1" t
    shift
    local inputs=()
    for t in "$@"; do
        if built "$t"; then inputs+=("$ROOT/target/$t/release/libaiux_uniffi.a"); fi
    done
    [ "${#inputs[@]}" -gt 0 ] || return 0
    mkdir -p "$OUT/lib/$name"
    lipo -create "${inputs[@]}" -output "$OUT/lib/$name/libaiux_uniffi.a"
    SLICES+=(-library "$OUT/lib/$name/libaiux_uniffi.a" -headers "$OUT/include")
}

# Header for every slice comes from the same codegen run.
BINDGEN_TARGET="${TARGETS[0]}"
if built aarch64-apple-darwin; then BINDGEN_TARGET=aarch64-apple-darwin; fi
cargo run -q -p aiux-uniffi --features cli --bin uniffi-bindgen -- \
    generate --library "$ROOT/target/$BINDGEN_TARGET/release/libaiux_uniffi.dylib" \
    --language swift --config bindings/uniffi/uniffi.toml \
    --out-dir "$OUT/gen" --no-format
cp "$OUT/gen/AIUXCoreFFI.h" "$OUT/include/AIUXCoreFFI.h"
# Consumers importing the clang module (pods, plain Xcode targets) need the
# FFI modulemap inside the xcframework headers dir.
cp "$OUT/gen/AIUXCoreFFI.modulemap" "$OUT/include/module.modulemap" 2>/dev/null || \
    cp "$HERE/Sources/AIUXCoreFFI/include/module.modulemap" "$OUT/include/module.modulemap"

if built aarch64-apple-ios; then
    SLICES+=(-library "$ROOT/target/aarch64-apple-ios/release/libaiux_uniffi.a" -headers "$OUT/include")
fi
fat_slice iossim x86_64-apple-ios aarch64-apple-ios-sim
fat_slice macos x86_64-apple-darwin aarch64-apple-darwin

xcodebuild -create-xcframework "${SLICES[@]}" -output "$OUT/AIUXCore.xcframework"

# An xcframework can't carry Swift sources — stage the generated Swift API
# beside it so consumers can compile `AiuxSession` into their own target.
mkdir -p "$OUT/Sources/AIUXCore"
mv "$OUT/gen/AIUXCore.swift" "$OUT/Sources/AIUXCore/AIUXCore.swift"

rm -rf "$OUT/gen"
echo "Wrote $OUT/AIUXCore.xcframework"
echo "Swift API → $OUT/Sources/AIUXCore/AIUXCore.swift (add to the consumer target)"
