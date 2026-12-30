#!/bin/zsh
set -euo pipefail

PROJECT_DIR="${0:A:h}"
APP_DIR="$PROJECT_DIR/build/TouchBar HUD A1990.app"
if [[ ! -d "$APP_DIR" ]]; then
  print -u2 'Build the app with ./build.sh first.'
  exit 1
fi

codesign --verify --deep --strict "$APP_DIR"

VERSION="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$APP_DIR/Contents/Info.plist")"
DIST_DIR="$PROJECT_DIR/dist"
ARCHIVE_NAME="TouchBarHUD-A1990-$VERSION.zip"
mkdir -p "$DIST_DIR"
rm -f "$DIST_DIR/$ARCHIVE_NAME" "$DIST_DIR/$ARCHIVE_NAME.sha256"
STAGING_DIR="$(mktemp -d "$DIST_DIR/.package.XXXXXX")"
trap 'rm -rf "$STAGING_DIR"' EXIT
mkdir -p "$STAGING_DIR/payload"
ditto --norsrc --noextattr --noqtn --noacl "$APP_DIR" "$STAGING_DIR/payload/TouchBar HUD A1990.app"
cp "$PROJECT_DIR/README.md" "$PROJECT_DIR/LICENSE" "$STAGING_DIR/payload/"
ditto -c -k --norsrc --noextattr --noqtn --noacl "$STAGING_DIR/payload" "$DIST_DIR/$ARCHIVE_NAME"
(cd "$DIST_DIR" && shasum -a 256 "$ARCHIVE_NAME" > "$ARCHIVE_NAME.sha256")
print -r -- "$DIST_DIR/$ARCHIVE_NAME"
print -r -- "$DIST_DIR/$ARCHIVE_NAME.sha256"
