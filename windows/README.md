# TouchBar Controls — Windows

A separate, native Windows x64 app: an on-screen **control strip** in the
style of the A1990 Touch Bar. It is useful on a Boot Camp MacBook Pro with a
dead Touch Bar display, or on any Windows desktop where a compact row of
Touch Bar-style controls is handy.

![TouchBar Controls on Windows](preview.png)

**This is not a live mirror.** It does not capture the physical Touch Bar or
reproduce Boot Camp's app-specific Touch Bar content. It draws a fixed row and
sends keys to the foreground Windows application.

## Controls

- **esc** — Escape.
- **Fn** — switches between the control row and **F1–F12**. The Fn button is
  highlighted blue in the function row.
- Control row — **symbol buttons** for brightness down/up (small/large sun),
  mute (speaker + cross), volume down/up (speaker + one/two waves), previous,
  play/pause, and next. The symbols are GDI+ vector drawings built into the
  app, so they do not depend on an icon font. **esc**, **Fn**, and **F1–F12**
  remain text keys.
- The symbol shapes use rounded line caps, firmer strokes, and rounded filled
  corners tuned toward macOS/SF-Symbols proportions. They are original drawings;
  no Apple artwork is bundled.
- **Right-click** the strip → **Exit TouchBar Controls**.
- The window uses `WS_EX_NOACTIVATE` and returns `MA_NOACTIVATE`; clicking it
  does not take focus from the app you were using.

## Requirements

- Windows 10 or 11, x86_64. No .NET runtime or Python is needed by the app.
- The brightness buttons run a short hidden Windows PowerShell command using
  the standard `WmiMonitorBrightness` / `WmiMonitorBrightnessMethods` WMI
  classes. If your display driver (including some Boot Camp configurations)
  does not expose WMI brightness, those two buttons will have no effect.
- Volume and media keys use `SendInput`; Esc and F1–F12 use `SendInput` too.
- **No additional drivers are required** for this app. It does not install a
  display, filter, or Touch Bar driver.
- The A1990 calibration (2170 / 2880 of the primary display) is built in. This
  is not a Windows-on-Apple-silicon app.

## Install

1. Copy `TouchBarControls.exe` anywhere convenient.
2. Double-click it. The strip appears at the bottom of the primary display's
   work area, above the taskbar.
3. Because this local build is **not code-signed**, Windows SmartScreen may show
   a warning. Choose **More info → Run anyway**.
4. To quit, right-click the strip and choose **Exit TouchBar Controls**.

To start it with Windows, press `Win+R`, enter `shell:startup`, and put a
shortcut to `TouchBarControls.exe` in that folder.

## Layout and sizing

- The strip has a black background, rounded top corners, a 6-point top/side
  bezel, a square bottom edge, and no shadow.
- It uses the primary monitor geometry in physical pixels with a
  Per-Monitor-V2-aware manifest. On the A1990's 2880-pixel-wide display, the
  content is 2170 pixels wide and 60 pixels high; with the top/side bezel the
  outer window is 2194 × 72 pixels. At a 1440 × 900 test desktop it is
  1097 × 36 logical pixels.
- It sits at the bottom of the Windows work area. A visible bottom taskbar is
  left uncovered; if the taskbar is auto-hidden, it meets the screen's bottom
  edge.
- A second launch exits because of a named single-instance mutex.

## Build

The Windows executable was cross-compiled from macOS with llvm-mingw 20261215
(UCRT). From this directory:

```bash
# Install llvm-mingw and point MINGW_BIN at its bin directory, or keep it
# at ./toolchains/llvm-mingw/bin.
MINGW_BIN="/path/to/llvm-mingw/bin" ./build.sh
./package.sh
```

The build compiles the C Win32 UI plus a small C++ GDI+ icon renderer:

```text
x86_64-w64-mingw32-clang   -O2 -Wall -Wextra -Werror -c main.c
x86_64-w64-mingw32-clang++ -O2 -Wall -Wextra -Werror -std=c++17 -c icons.cpp
x86_64-w64-mingw32-clang++ -static -municode -mwindows ... -lgdiplus
```

Producing a PE32+ x86-64 Windows GUI executable. The manifest enables
Per-Monitor-V2 DPI awareness; the app icon, controls, and manifest are embedded
as resources. GDI+ is a standard Windows component; the C++ runtime is linked
statically, so no extra runtime DLL is needed.

## What was tested

- Cross-compiled cleanly with `-Wall -Wextra -Werror`.
- Ran under Wine 9.0 on Ubuntu 24.04 x86_64 with Xvfb + Openbox:
  - Window was **1097 × 36** at the bottom of a 1440 × 900 desktop.
  - Clicking **Fn** switched to the 14-button F1–F12 row.
  - Right-click showed the exit menu.
  - A second launch exited; the single-instance mutex worked.
- A focused Win32 test window (`tests/keytest.c`) received `VK_ESCAPE` and
    `VK_F1` from the strip's `SendInput` calls, and retained focus throughout.
- The same test passed with the vector-icon build: clicking the icon buttons
  left focus on the test window and Fn/F1 still delivered `VK_F1`.
- Brightness uses Windows WMI/PowerShell and could not be exercised under
  Wine. The WMI path and real Boot Camp display brightness still need a test on
  actual Windows.

Not tested on a real Windows installation or a Boot Camp A1990 in this session.
Because the executable is unsigned, SmartScreen may warn on first launch.

## Files

- `src/main.c` — Win32/GDI implementation
- `src/app.manifest`, `src/app.rc`
- `assets/app.ico`, `assets/app.png`
- `tests/keytest.c` — focused-key test helper used under Wine
- `build.sh`, `package.sh`
- `preview.png` — Wine-rendered UI preview
- `LICENSE` — MIT

## License

MIT. See [LICENSE](LICENSE).
