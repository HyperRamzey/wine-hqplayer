#!/usr/bin/env bash
# Remove the netapi32 shim and its per-application DLL override.
#
#   shim/uninstall-shim.sh
#
# Environment:
#   HQPLAYER_PREFIX    Wine prefix   (default: ~/Faugus/default)
#   HQPLAYER_WINE_BIN  wine binary used for "reg delete" (optional)
set -u

REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
PREFIX=${HQPLAYER_PREFIX:-$HOME/Faugus/default}
APP_DIR="$PREFIX/drive_c/Program Files/Signalyst/HQPlayer 4 Pro"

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

rm -f "$APP_DIR/netapi32.dll" || true
if WINE_BIN=$(find_wine); then
    WINEPREFIX="$PREFIX" WINEDEBUG=-all timeout 60 "$WINE_BIN" reg delete \
        'HKCU\Software\Wine\AppDefaults\HQPlayer4Pro.exe\DllOverrides' \
        /v netapi32 /f >/dev/null 2>&1 || true
fi
echo "removed $APP_DIR/netapi32.dll and its DllOverrides entry"
