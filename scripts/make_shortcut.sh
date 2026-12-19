#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Create a desktop entry and a ~/.local/bin wrapper.
set -euo pipefail

DEST="${1:?missing installation directory}"
ICON_SRC="${2:-$DEST/icon.png}"

APPS_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
BIN_DIR="${XDG_BIN_HOME:-$HOME/.local/bin}"
mkdir -p "$APPS_DIR" "$BIN_DIR"

ICON_PATH="$DEST/icon.png"
if [[ -f "$ICON_SRC" && ! "$ICON_SRC" -ef "$ICON_PATH" ]]; then
    cp -f "$ICON_SRC" "$ICON_PATH"
fi
[[ -f "$ICON_PATH" ]] || ICON_PATH="applications-games"

cat > "$APPS_DIR/dcs-black-shark.desktop" <<EOF
[Desktop Entry]
Name=DCS: Чёрная акула
Name[en]=DCS: Black Shark
GenericName=Вертолётный симулятор
GenericName[en]=Helicopter simulator
Comment=DCS: Black Shark / Ka-50 1.0.2 через Wine и DXVK
Comment[en]=DCS: Black Shark / Ka-50 1.0.2 through Wine and DXVK
Exec="$DEST/run.sh"
Path=$DEST
Type=Application
Categories=Game
Keywords=flight;helicopter;simulator;Ka-50;Black Shark;DCS;
StartupNotify=true
Icon=$ICON_PATH
EOF

cat > "$BIN_DIR/dcs-black-shark" <<EOF
#!/usr/bin/env bash
exec "$DEST/run.sh" "\$@"
EOF
chmod +x "$BIN_DIR/dcs-black-shark"

if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database "$APPS_DIR" >/dev/null 2>&1 || true
fi

echo "  desktop entry: $APPS_DIR/dcs-black-shark.desktop"
echo "  command:       $BIN_DIR/dcs-black-shark"
