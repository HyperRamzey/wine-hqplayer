#!/usr/bin/env bash
# Install the netapi32 shim into the HQPlayer directory and enable the
# per-application DLL override. The rest of the prefix keeps Wine's builtin.
#
#   shim/install-shim.sh
#
# Environment:
#   HQPLAYER_PREFIX    Wine prefix   (default: ~/Faugus/default)
#   HQPLAYER_WINE_BIN  wine binary used for "reg add" (first existing one wins)
set -euo pipefail

REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
PREFIX=${HQPLAYER_PREFIX:-$HOME/Faugus/default}
APP_DIR="$PREFIX/drive_c/Program Files/Signalyst/HQPlayer 4 Pro"
DLL=$REPO/shim/netapi32.dll

[ -f "$DLL" ] || { echo "missing $DLL (run shim/build-shim.sh)" >&2; exit 1; }
[ -f "$APP_DIR/HQPlayer4Pro.exe" ] || {
    echo "HQPlayer4Pro.exe not found in $APP_DIR" >&2
    exit 1
}

find_wine() {
    local c
    for c in "${HQPLAYER_WINE_BIN:-}" \
             "$HOME/work/wine-build/wine-hqplayer/tools/wine/wine" \
             "$HOME/work/wine-build/wine-hqplayer/wine" \
             "$HOME/.local/share/Steam/compatibilitytools.d/Proton-CachyOS Latest/files/bin/wine" \
             "$HOME/.steam/steam/compatibilitytools.d/Proton-CachyOS Latest/files/bin/wine"; do
        [ -n "$c" ] && [ -x "$c" ] && { printf '%s\n' "$c"; return 0; }
    done
    command -v wine >/dev/null 2>&1 && { command -v wine; return 0; }
    return 1
}
WINE_BIN=$(find_wine) || { echo "no wine binary found; set HQPLAYER_WINE_BIN" >&2; exit 1; }

cp -f "$DLL" "$APP_DIR/netapi32.dll"
WINEPREFIX="$PREFIX" WINEDEBUG=-all timeout 60 "$WINE_BIN" reg add \
    'HKCU\Software\Wine\AppDefaults\HQPlayer4Pro.exe\DllOverrides' \
    /v netapi32 /t REG_SZ /d native /f >/dev/null

echo "installed $APP_DIR/netapi32.dll"
echo "override: HKCU\\Software\\Wine\\AppDefaults\\HQPlayer4Pro.exe\\DllOverrides netapi32=native"
