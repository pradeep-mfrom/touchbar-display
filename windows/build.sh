#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
MINGW_BIN="${MINGW_BIN:-$PROJECT_DIR/toolchains/llvm-mingw/bin}"
CC="$MINGW_BIN/x86_64-w64-mingw32-clang"
CXX="$MINGW_BIN/x86_64-w64-mingw32-clang++"
WINDRES="$MINGW_BIN/x86_64-w64-mingw32-windres"

if [[ ! -x "$CC" || ! -x "$CXX" || ! -x "$WINDRES" ]]; then
    echo "llvm-mingw not found at $MINGW_BIN" >&2
    echo "Install llvm-mingw or set MINGW_BIN to its bin directory." >&2
    exit 1
fi

mkdir -p "$PROJECT_DIR/build"
(
    cd "$PROJECT_DIR/src"
    "$WINDRES" app.rc -O coff -o app.res
    "$CC" -O2 -Wall -Wextra -Werror -c main.c -o main.o
    "$CXX" -O2 -Wall -Wextra -Werror -std=c++17 -c icons.cpp -o icons.o
    "$CXX" -static -municode -mwindows -o "$PROJECT_DIR/build/TouchBarControls.exe" \
        main.o icons.o app.res -luser32 -lgdi32 -lshell32 -lgdiplus -lole32
    rm -f main.o icons.o
)
printf 'Built %s\n' "$PROJECT_DIR/build/TouchBarControls.exe"
