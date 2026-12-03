#!/usr/bin/env bash
# Build the native netapi32.dll shim for HQPlayer 4 Pro.
#
#   shim/build-shim.sh [output.dll]   (default: shim/netapi32.dll)
#
# Requires the mingw-w64 x86_64 cross compiler (pacman: mingw-w64-gcc).
set -euo pipefail

REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
OUT=${1:-$REPO/shim/netapi32.dll}
CC=${MINGW_CC:-x86_64-w64-mingw32-gcc}

if ! command -v "$CC" >/dev/null 2>&1; then
    echo "missing $CC (install mingw-w64-gcc)" >&2
    exit 1
fi

"$CC" -O2 -shared -Wall -Wextra \
    -o "$OUT" \
    "$REPO/shim/netapi32_version_shim.c" \
    "$REPO/shim/netapi32.def" \
    -lkernel32 -ladvapi32

echo "built $OUT"
