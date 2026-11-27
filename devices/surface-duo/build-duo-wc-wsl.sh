#!/usr/bin/env bash
# Cross-build duo-wc for Duo1 without Docker (WSL Ubuntu + aarch64 multilib).
# Usage: bash devices/surface-duo/build-duo-wc-wsl.sh
set -euo pipefail
HERE="$(cd "$(dirname "$0")/../.." && pwd)"
SRC="$HERE/compositor/duo-wc"
OUT="$HERE/devices/surface-duo/out"
mkdir -p "$OUT" "$HOME/.cache/duo-wc-cargo"

. "$HOME/.cargo/env" 2>/dev/null || . /root/.cargo/env
rustup target add aarch64-unknown-linux-gnu >/dev/null

export CARGO_HOME="${CARGO_HOME:-$HOME/.cache/duo-wc-cargo}"
export CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER=aarch64-linux-gnu-gcc
export CC_aarch64_unknown_linux_gnu=aarch64-linux-gnu-gcc
export CXX_aarch64_unknown_linux_gnu=aarch64-linux-gnu-g++
export PKG_CONFIG_ALLOW_CROSS=1
export PKG_CONFIG_LIBDIR=/usr/lib/aarch64-linux-gnu/pkgconfig:/usr/share/pkgconfig
export BINDGEN_EXTRA_CLANG_ARGS="--target=aarch64-linux-gnu -I/usr/include/aarch64-linux-gnu"

cd "$SRC"
# jammy may lack libdisplay-info; smithay feature may still need it — try build
cargo build --release --locked -j "${JOBS:-8}" --target aarch64-unknown-linux-gnu
cp -f target/aarch64-unknown-linux-gnu/release/duo-wc "$OUT/duo-wc"
ls -l "$OUT/duo-wc"
file "$OUT/duo-wc"
echo BUILD_OK
