#!/usr/bin/env bash
# Clone, patch and build Wine for HQPlayer 4 Pro.
#
#   scripts/build-wine.sh
#
# Environment:
#   WINE_SRC      build/source tree  (default: ~/work/wine-build/wine-hqplayer)
#   WINE_TAG      Wine release tag   (default: wine-11.22)
#   WINE_GIT_URL  Wine git remote    (default: https://gitlab.winehq.org/wine/wine.git)
#   JOBS          make -j value      (default: nproc)
#
# The tree is built in place; scripts/run-hqplayer.sh expects <tree>/wine.
set -euo pipefail

REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
WINE_SRC=${WINE_SRC:-$HOME/work/wine-build/wine-hqplayer}
WINE_TAG=${WINE_TAG:-wine-11.22}
WINE_GIT_URL=${WINE_GIT_URL:-https://gitlab.winehq.org/wine/wine.git}
PATCH=$REPO/patches/0001-netapi32-report-real-nt-version.patch
JOBS=${JOBS:-$(nproc)}

mkdir -p "$(dirname "$WINE_SRC")"
if [ -d "$WINE_SRC/.git" ]; then
    echo "using existing tree $WINE_SRC"
    git -C "$WINE_SRC" fetch --depth 1 --force origin \
        "refs/tags/$WINE_TAG:refs/tags/$WINE_TAG"
    git -C "$WINE_SRC" checkout "$WINE_TAG"
else
    git clone --depth 1 --branch "$WINE_TAG" "$WINE_GIT_URL" "$WINE_SRC"
fi

cd "$WINE_SRC"
if git apply --check "$PATCH" 2>/dev/null; then
    git apply "$PATCH"
    echo "applied $(basename "$PATCH")"
elif git apply --reverse --check "$PATCH" 2>/dev/null; then
    echo "patch already applied"
else
    echo "error: $(basename "$PATCH") does not apply to $WINE_TAG" >&2
    exit 1
fi

if [ ! -f config.status ]; then
    if [ -z "${CC:-}" ] && command -v ccache >/dev/null 2>&1; then
        export CC="ccache gcc"
    fi
    ./configure --disable-tests \
        --host="$(gcc -dumpmachine)" --build="$(gcc -dumpmachine)" \
        --enable-archs=i386,x86_64
fi

make -j"$JOBS"
echo "Wine build complete: $WINE_SRC/wine"
