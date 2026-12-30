#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$PROJECT_DIR"

command -v pkg-config >/dev/null || {
    echo "pkg-config is required." >&2
    exit 1
}

mkdir -p build
gcc -O2 -Wall -Wextra -Werror \
    src/main.c -o build/touchbar-controls \
    $(pkg-config --cflags --libs gtk+-3.0 xtst x11 xext) -lm
strip build/touchbar-controls 2>/dev/null || true
printf 'Built %s\n' "$PROJECT_DIR/build/touchbar-controls"
