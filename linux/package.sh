#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$PROJECT_DIR"
VERSION="1.0.2"
DIST="$PROJECT_DIR/dist"

if [[ ! -x build/touchbar-controls ]]; then
    ./build.sh
fi
mkdir -p "$DIST"

DEB_STAGE="$(mktemp -d)"
TAR_STAGE="$(mktemp -d)"
trap 'rm -rf "$DEB_STAGE" "$TAR_STAGE"' EXIT

install -Dm755 build/touchbar-controls "$DEB_STAGE/usr/bin/touchbar-controls"
install -Dm644 packaging/touchbar-controls.desktop \
    "$DEB_STAGE/usr/share/applications/touchbar-controls.desktop"
for size in 16 32 48 64 128 256; do
    install -Dm644 "assets/hicolor/${size}x${size}/apps/touchbar-controls.png" \
        "$DEB_STAGE/usr/share/icons/hicolor/${size}x${size}/apps/touchbar-controls.png"
done
install -Dm644 README.md "$DEB_STAGE/usr/share/doc/touchbar-controls/README.md"
install -Dm644 LICENSE "$DEB_STAGE/usr/share/doc/touchbar-controls/LICENSE"
install -Dm644 packaging/copyright "$DEB_STAGE/usr/share/doc/touchbar-controls/copyright"
install -Dm644 preview.png "$DEB_STAGE/usr/share/doc/touchbar-controls/preview.png"

mkdir -p "$DEB_STAGE/DEBIAN"
installed_size="$(du -sk "$DEB_STAGE/usr" | cut -f1)"
cat > "$DEB_STAGE/DEBIAN/control" <<EOF
Package: touchbar-controls
Version: ${VERSION}
Section: utils
Priority: optional
Architecture: amd64
Depends: libgtk-3-0t64 | libgtk-3-0, libxtst6, libx11-6, libxext6
Installed-Size: ${installed_size}
Maintainer: Pradeep Gangisetti <pradeepgangisetti@localhost>
Description: On-screen TouchBar controls for X11
 A bottom-docked control strip for T2 MacBook Pro models running Linux.
 It provides Esc, an Fn/media-row switch, F1-F12, brightness, volume,
 and media keys in a compact window that sits above the taskbar.
 .
 This is a control strip, not a live mirror of the physical Touch Bar.
 It requires an X11/Xorg session and does not run on GNOME Wayland.
EOF

cat > "$DEB_STAGE/DEBIAN/postinst" <<'EOF'
#!/bin/sh
set -e
if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database -q /usr/share/applications || true
fi
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
    gtk-update-icon-cache -q -t /usr/share/icons/hicolor || true
fi
EOF
chmod 0755 "$DEB_STAGE/DEBIAN/postinst"
cat > "$DEB_STAGE/DEBIAN/postrm" <<'EOF'
#!/bin/sh
set -e
if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database -q /usr/share/applications || true
fi
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
    gtk-update-icon-cache -q -t /usr/share/icons/hicolor || true
fi
EOF
chmod 0755 "$DEB_STAGE/DEBIAN/postrm"

dpkg-deb --root-owner-group --build "$DEB_STAGE" \
    "$DIST/touchbar-controls_${VERSION}_amd64.deb" >/dev/null

install -Dm755 build/touchbar-controls "$TAR_STAGE/touchbar-controls"
install -Dm644 packaging/touchbar-controls.desktop "$TAR_STAGE/touchbar-controls.desktop"
install -Dm644 assets/hicolor/256x256/apps/touchbar-controls.png "$TAR_STAGE/touchbar-controls.png"
install -Dm644 README.md LICENSE preview.png install.sh "$TAR_STAGE/"
chmod 0755 "$TAR_STAGE/install.sh"
tar -C "$TAR_STAGE" -czf \
    "$DIST/TouchBarControls-Linux-x86_64-${VERSION}.tar.gz" .

(
    cd "$DIST"
    sha256sum "touchbar-controls_${VERSION}_amd64.deb" \
        "TouchBarControls-Linux-x86_64-${VERSION}.tar.gz" > SHA256SUMS
)
printf '%s\n' \
    "$DIST/touchbar-controls_${VERSION}_amd64.deb" \
    "$DIST/TouchBarControls-Linux-x86_64-${VERSION}.tar.gz" \
    "$DIST/SHA256SUMS"
