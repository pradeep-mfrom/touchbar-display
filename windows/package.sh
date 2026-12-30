#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$PROJECT_DIR"
VERSION="1.0.2"
DIST="$PROJECT_DIR/dist"
ARCHIVE="TouchBarControls-Windows-x86_64-${VERSION}.zip"

if [[ ! -f build/TouchBarControls.exe ]]; then
    ./build.sh
fi
mkdir -p "$DIST"
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT

cp build/TouchBarControls.exe README.md LICENSE preview.png "$STAGE/"
rm -f "$DIST/$ARCHIVE" "$DIST/$ARCHIVE.sha256"
(
    cd "$STAGE"
    zip -X -q -r "$DIST/$ARCHIVE" .
)
if command -v shasum >/dev/null 2>&1; then
    (cd "$DIST" && shasum -a 256 "$ARCHIVE" > "$ARCHIVE.sha256")
else
    (cd "$DIST" && sha256sum "$ARCHIVE" > "$ARCHIVE.sha256")
fi
printf '%s\n' "$DIST/$ARCHIVE" "$DIST/$ARCHIVE.sha256"
