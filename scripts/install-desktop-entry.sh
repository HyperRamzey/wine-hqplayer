#!/usr/bin/env bash
# Install a KDE/GNOME application-menu entry for HQPlayer 4 Pro.
#
#   scripts/install-desktop-entry.sh
#
# Writes ~/.local/share/applications/hqplayer4pro.desktop and refreshes the
# desktop and KDE service caches so the entry shows up in Kickoff (Super key).
set -euo pipefail

REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
RUN=$REPO/scripts/run-hqplayer.sh
APPS=${XDG_DATA_HOME:-$HOME/.local/share}/applications
DEST=$APPS/hqplayer4pro.desktop
ICON=audio-x-generic

chmod +x "$RUN"
mkdir -p "$APPS"

# Use the extracted application icon when it is present next to this repo.
if [ -f "$REPO/Icon/hqplayer4pro.png" ]; then
    ICONS=${XDG_DATA_HOME:-$HOME/.local/share}/icons/hicolor/128x128/apps
    mkdir -p "$ICONS"
    cp -f "$REPO/Icon/hqplayer4pro.png" "$ICONS/hqplayer4pro.png"
    ICON=hqplayer4pro
fi

cat > "$DEST" <<EOF
[Desktop Entry]
Type=Application
Version=1.0
Name=HQPlayer 4 Pro
GenericName=High-Quality Audio Player
Comment=Signalyst HQPlayer 4 Pro under patched Wine
Exec=$RUN
TryExec=$RUN
Icon=$ICON
Terminal=false
Categories=AudioVideo;Audio;Player;
StartupWMClass=hqplayer4pro.exe
EOF
chmod +x "$DEST"

update-desktop-database "$APPS" >/dev/null 2>&1 || true
if command -v kbuildsycoca6 >/dev/null 2>&1; then
    kbuildsycoca6 --noincremental >/dev/null 2>&1 || true
fi
echo "installed $DEST"
