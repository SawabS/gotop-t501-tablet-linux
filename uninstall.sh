#!/usr/bin/env bash
# Removes everything install.sh put on the system.
# Usage: ./uninstall.sh [--no-system]
set -euo pipefail

BIN_NAME="v1060p"
SERVICE_NAME="gotop-tablet"
BIN_DIR="${XDG_BIN_HOME:-$HOME/.local/bin}"
DATA_DIR="${XDG_DATA_HOME:-$HOME/.local/share}"
UNIT_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"
SV_DIR="${RUNSV_DIR:-$HOME/.local/service}"
DO_SYSTEM=1
[ "${1:-}" = "--no-system" ] && DO_SYSTEM=0

[ "$(id -u)" -eq 0 ] && { echo "Run as your normal user, not root." >&2; exit 1; }

echo "==> Stopping and removing the user service"
if [ -d /run/systemd/system ]; then
    SERVICE_NAME+=.service
    systemctl --user disable --now "$SERVICE_NAME" 2>/dev/null || true
    rm -f "$UNIT_DIR/$SERVICE_NAME"
    rm -rf "$UNIT_DIR/$SERVICE_NAME.d"
    systemctl --user daemon-reload || true
elif [ -d /run/runit ]; then
    sv down "$SV_DIR/$SERVICE_NAME" 2>/dev/null || true
    rm -rf "$SV_DIR/$SERVICE_NAME"
fi

echo "==> Removing driver files"
rm -f "$BIN_DIR/$BIN_NAME" "$DATA_DIR/applications/gotop-tablet.desktop"
rm -f "$DATA_DIR"/locale/*/LC_MESSAGES/"$BIN_NAME".mo

if [ "$DO_SYSTEM" -eq 1 ]; then
    echo "==> Removing udev rule and uinput autoload (sudo)"
    sudo rm -f /etc/udev/rules.d/70-gotop-tablet.rules /etc/modules-load.d/gotop-tablet-uinput.conf
    sudo udevadm control --reload-rules
fi

echo "Done. Replug the tablet to return it to the kernel's generic (reduced-area) mode."
