#!/usr/bin/env bash
# Generate UniFFI Kotlin bindings + native libraries.
#
#   bash bindings/kotlin/generate.sh
#
# Produces (all under build/generated — regenerated, never committed):
#   build/generated/uniffi/aiux/aiux.kt   generated Kotlin API (package aiux)
#   build/generated/jniLibs/<abi>/*.so    Android native libs, when an NDK +
#                                         cargo-ndk are available (CI/release)
#   target/debug/libaiux_uniffi.{so,dylib} host lib used by JVM unit tests
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
cd "$ROOT"

# Debug host .so: JNA loads this in desktop JVM unit tests (jna.library.path).
# AIUX_SKIP_HOST_DEBUG=1 skips it for app builds that never run those tests.
[ "${AIUX_SKIP_HOST_DEBUG:-}" = "1" ] || cargo build -p aiux-uniffi
# Release: feed bindgen metadata + AAR packaging.
cargo build -p aiux-uniffi --release

OUT="$HERE/build/generated/uniffi"
rm -rf "$OUT"
mkdir -p "$OUT"

# Host lib extension differs per platform (.dylib on macOS, .so elsewhere).
case "$(uname -s)" in
    Darwin) LIB_EXT="dylib" ;;
    *) LIB_EXT="so" ;;
esac

cargo run -q -p aiux-uniffi --features cli --bin uniffi-bindgen -- \
    generate --library "$ROOT/target/release/libaiux_uniffi.$LIB_EXT" \
    --language kotlin \
    --config bindings/uniffi/uniffi.toml \
    --out-dir "$OUT" --no-format

echo "Kotlin bindings → bindings/kotlin/build/generated/uniffi/aiux/aiux.kt"

# Android ABI slices (arm64-v8a, armeabi-v7a, x86_64). Requires an NDK +
# cargo-ndk; skipped on hosts without one (e.g. the dev box — Android slices
# build on CI, which ships ANDROID_NDK_*).
NDK_HOME="${ANDROID_NDK_HOME:-${ANDROID_NDK_LATEST_HOME:-${ANDROID_NDK_ROOT:-}}}"
if [ -z "$NDK_HOME" ] && [ -d "${ANDROID_HOME:-}/ndk" ]; then
    NDK_HOME="$(ls -d "$ANDROID_HOME"/ndk/* 2>/dev/null | sort -V | tail -1 || true)"
fi

if [ -n "$NDK_HOME" ]; then
    command -v cargo-ndk >/dev/null 2>&1 || cargo install cargo-ndk --version "^4"
    # Opt-in filter for local builds, e.g. AIUX_ANDROID_ABIS="arm64-v8a".
    read -r -a ABIS <<<"${AIUX_ANDROID_ABIS:-arm64-v8a armeabi-v7a x86_64}"
    RUST_TARGETS=()
    NDK_ARGS=()
    for abi in "${ABIS[@]}"; do
        case "$abi" in
            arm64-v8a) RUST_TARGETS+=(aarch64-linux-android) ;;
            armeabi-v7a) RUST_TARGETS+=(armv7-linux-androideabi) ;;
            x86_64) RUST_TARGETS+=(x86_64-linux-android) ;;
            *) echo "error: unsupported ABI in AIUX_ANDROID_ABIS: $abi" >&2; exit 1 ;;
        esac
        NDK_ARGS+=(-t "$abi")
    done
    rustup target add "${RUST_TARGETS[@]}"
    export ANDROID_NDK_HOME="$NDK_HOME"
    cargo ndk \
        "${NDK_ARGS[@]}" \
        -o "$HERE/build/generated/jniLibs" \
        build -p aiux-uniffi --release
    echo "Android JNI libs (${ABIS[*]}) → bindings/kotlin/build/generated/jniLibs"
else
    echo "note: no Android NDK found — skipping Android .so slices (host .so built; tests still run)"
fi
