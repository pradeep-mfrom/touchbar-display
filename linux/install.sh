#!/bin/sh
set -eu

HERE="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
PREFIX="${PREFIX:-/usr/local}"

if [ "$(id -u)" -ne 0 ]; then
    echo "Run this installer with sudo: sudo ./install.sh" >&2
    exit 1
fi

install -Dm755 "$HERE/touchbar-controls" "$PREFIX/bin/touchbar-controls"
install -Dm644 "$HERE/touchbar-controls.desktop" \
    "$PREFIX/share/applications/touchbar-controls.desktop"
install -Dm644 "$HERE/touchbar-controls.png" \
    "$PREFIX/share/icons/hicolor/256x256/apps/touchbar-controls.png"

if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database -q "$PREFIX/share/applications" || true
fi
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
    gtk-update-icon-cache -q -t "$PREFIX/share/icons/hicolor" || true
fi

echo "Installed TouchBar Controls to $PREFIX."
echo "Start it from an X11/Xorg session with: touchbar-controls"
