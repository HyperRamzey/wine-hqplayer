#!/usr/bin/env bash
# Launch Signalyst HQPlayer 4 Pro with a netapi32-patched Wine.
#
#   scripts/run-hqplayer.sh          start (foreground; Ctrl-C to quit)
#   scripts/run-hqplayer.sh --stop   stop the app and the prefix's wineserver
#
# Environment:
#   HQPLAYER_PREFIX  Wine prefix         (default: ~/Faugus/default)
#   HQPLAYER_WINE    Wine tree           (default: ~/work/wine-build/wine-hqplayer)
#   WINEDEBUG        Wine debug channels (default: -all)
set -u
REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
PREFIX=${HQPLAYER_PREFIX:-$HOME/Faugus/default}
WINE=${HQPLAYER_WINE:-$HOME/work/wine-build/wine-hqplayer}
APP='C:\Program Files\Signalyst\HQPlayer 4 Pro\HQPlayer4Pro.exe'
EXE="$PREFIX/drive_c/Program Files/Signalyst/HQPlayer 4 Pro/HQPlayer4Pro.exe"

if [ -x "$WINE/tools/wine/wine" ]; then
    WINE_BIN=$WINE/tools/wine/wine
    WINESERVER_BIN=$WINE/server/wineserver
elif [ -x "$WINE/bin/wine" ]; then
    WINE_BIN=$WINE/bin/wine
    WINESERVER_BIN=$WINE/bin/wineserver
else
    echo "no wine found under $WINE (expected tools/wine/wine or bin/wine)" >&2
    exit 1
fi

if [ "${1:-}" = "--stop" ]; then
    pkill -f 'HQPlayer4Pr[o].exe' 2>/dev/null
    sleep 1
    WINEPREFIX="$PREFIX" timeout 30 "$WINESERVER_BIN" -k 2>/dev/null
    echo "stopped"
    exit 0
fi

[ -f "$EXE" ] || { echo "HQPlayer 4 Pro is not installed in $PREFIX" >&2; exit 1; }

cd "$WINE" || exit 1
# WINEDEBUG is quiet by default but stays overridable: WINEDEBUG=+loaddll
# or +module is needed when working out what the application loads.
exec env WINEPREFIX="$PREFIX" WINEDEBUG="${WINEDEBUG:--all}" \
    "$WINE_BIN" "$APP" "$@"
