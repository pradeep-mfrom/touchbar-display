# Changelog

## Repository cleanup — 2026-12-30

- Repackaged the macOS HUD as build 4 with a neutral bundle identifier.
- Removed unrelated references from the repository documentation and history
  so the project contains only the Touch Bar display apps.

## 1.0.2 — 2026-12-30

- Refined the Linux and Windows control symbols toward macOS/SF-Symbols-like
  proportions: larger glyphs, firmer stroke weight, and rounded corners on the
  filled shapes.
- Kept all symbols as original vector drawings; no Apple system assets were
  copied or redistributed.
- Re-tested icon clicks and key injection on both Linux and Windows.

## 1.0.1 — 2026-12-30

### Linux and Windows TouchBar Controls

- Replaced the word labels on brightness, mute, volume, previous, play/pause,
  and next with readable vector symbol icons.
- Linux draws the symbols with Cairo; Windows draws them with native GDI+.
  No icon theme, icon font, or external asset is needed.
- `esc`, `Fn`, and `F1–F12` remain text keys, matching the character of the
  macOS Touch Bar controls.
- No additional drivers are required for either control strip.
- Windows statically links its C++ runtime; only standard Windows components
  are needed.
- Added final icon-build click tests on Linux and Windows.

## 1.0.0 — 2026-12-30

- Initial repository.
- macOS TouchBar HUD A1990 true mirror.
- Linux and Windows TouchBar Controls on-screen control strips.
