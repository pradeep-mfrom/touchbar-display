# TouchBar HUD A1990

An always-visible fork of [TouchBar HUD](https://github.com/kebinbin/TouchBarHUD)
0.5.2 for the 2018 15-inch MacBook Pro (**MacBookPro15,1 / A1990**) whose Touch
Bar touch input works but whose OLED/backlight does not.

It mirrors the real macOS Touch Bar at the bottom of the built-in display. It is
a **mirror**, not a generator: it does not create fake buttons or restore a dead
Touch Bar.

This app only reads and displays the current Touch Bar stream.

Current build: **1.0.0 (4)** — bottom-flush bezel and reliable mouse-permission checks.

## Changes from upstream TouchBar HUD 0.5.2

| Issue | Upstream behavior | This fork |
|---|---|---|
| Hides by itself | Auto-reveal/hide timer, default 3 s hide delay | **No hide timer and no automatic hide.** The auto-reveal, keep-visible, and hide-delay controls were removed. |
| Blank frame closes the mirror | `orderOut:` when no Touch Bar surface exists | Blank/stopped frames clear the image but **keep the mirror window visible**. |
| Full-screen apps | Status-level panel; full-screen Space matrix untested | Screen-saver-level nonactivating panel with all-Spaces, full-screen-auxiliary, stationary, and ignores-cycle behavior. It cannot be hidden by app deactivation and is re-asserted after full-screen Space transitions. |
| Length | Mixture of model profiles and a 12 pt decorative frame around the image | Locked to the A1990 calibration. The mirror content itself occupies **2170 / 2880** of the built-in display width. There is a **6 pt black bezel at the top and sides** and **no bottom bezel**, so the icons have breathing room and the lower edge meets the display bezel. |
| Appearance | Rounded black container | Top corners have **9 pt continuous rounding**. The bottom corners are square, the window has no shadow, and the strip sits flush against the bottom of the visible display. |
| Mouse clicks | Accessibility permission is cached until menu/state refresh | Every press re-checks Accessibility. A denied press offers an in-app **Open System Settings** prompt. Permission is still required before any click is forwarded. |
| Alignment controls | 10 pt width steps, 5 pt horizontal steps | Adds 1 pt width and horizontal steps alongside 5 pt steps. Reset returns to the A1990 width. |

Remaining manual/necessary hide cases:

- Option-Command-T or **Show/Hide Touch Bar** in the menu bar.
- Sleep or an inactive user session.
- Built-in display unavailable (for example, clamshell mode). It reconnects and
  shows itself again when the display and session return, unless you hid it
  manually.

## A1990 physical sizing

The fork uses the upstream A1990 calibration:

```text
Touch Bar native width:   2170 px
Built-in display width:   2880 px
Fraction of screen width: 2170 / 2880 = 0.7534722… = 75.347%
```

The visible mirror width is:

```text
built-in display width in AppKit points × 2170 / 2880
```

Height follows the live Touch Bar source aspect ratio (2170 × 60 is the A1990's
native aspect) plus a 6 pt top bezel. This scales correctly when macOS changes
the display resolution.

Examples for a 2170 × 60 Touch Bar source:

| Built-in display point width | Mirror content | Panel (6 pt top/side bezel, no bottom bezel) |
|---|---:|---:|
| 1440 pt | 1085 × 30 pt | 1097 × 36 pt |
| 1680 pt | 1266 × 35 pt | 1278 × 41 pt |

The panel surrounds the content view. The content view is inset 6 pt at the top
and sides, 0 pt at the bottom, and is still exactly the calibrated A1990 image
width. The black bezel and top-rounded corners are decorative; they do not
squeeze the icons. On the 1680-point M1 test display the live panel measured
1278 × 44 because that machine reports a 1004 × 30 source aspect; its panel
bottom and visible-frame bottom were both 0.

The panel is placed on the bottom edge of the **usable** display. With the Dock
auto-hidden on the left, as on the test M1, that is the raw bottom of the screen,
so the strip meets the black display bezel. If the Dock is moved to the bottom
and left visible, the strip stays above the Dock instead of covering it.

### A1990 vs A2338 (M1 13-inch) Touch Bar width

They are not the same Touch Bar:

| Model | Main display | Touch Bar | Width fraction |
|---|---:|---:|---:|
| A1990 / MacBookPro15,1 | 2880 × 1800 | 2170 × 60 | 2170 / 2880 = **75.35%** |
| A2338 / MacBookPro17,1 | 2560 × 1600 | 2008 × 60 | 2008 / 2560 = **78.44%** |

At a 1680-point desktop, the A1990 calibration draws the mirror at 1266 pt wide.
The M1 A2338's physical bar corresponds to about 1318 pt at the same desktop
scale, a difference of roughly 52 pt. That is exactly why the real bar on the M1
looks slightly wider. The A1990 bar is also physically longer because the
15-inch chassis is wider than the 13-inch chassis. This build intentionally
stays locked to A1990 sizing; A2338 support would require model detection and a
separate 2008/2560 profile.

Sources: [Apple A1990 display specification](https://support.apple.com/uk-ua/111949),
[Apple A2338 display specification](https://support.apple.com/lt-lt/111893),
[A1990 Touch Bar 2170 × 60](https://www.notebookcheck.net/Apple-MacBook-Pro-15-2018-Series.327654.0.html),
and [M1 Touch Bar DRM mode 60 × 2008](https://github.com/omacom/omarchy-mac-pkgs/issues/95).

This is a calibrated estimate derived from the A1990's native Touch Bar
geometry, not a measurement of every panel or flex cable. Use **Physical
alignment** to fine-tune for your screen and viewing position:

- Make 1 pt narrower / wider
- Make 5 pt narrower / wider
- Move left/right 1 pt or 5 pt
- Reset to A1990 physical width

The settings are saved. The menu shows the calibration as
`A1990 width: 2170 / 2880 px (75.35% of display)`.

## Requirements

- Intel MacBookPro15,1 (A1990), macOS 13 or later. The upstream release was
  tested on this model with macOS 15.7.9.
- A physical Touch Bar whose touch input works and whose display/backlight is
  still readable only through the main screen.
- Ad-hoc signed and not notarized. Built for **Intel x86_64**. It also launched
  on the M1 test host under Rosetta and connected to the Touch Bar backend, but
  its fixed A1990 width is not calibrated for the 13-inch M1, so this build is
  intended for the A1990 only.

## Install on the A1990

1. Copy the zip to the Mac and verify it:

   ```bash
   shasum -a 256 -c TouchBarHUD-A1990-1.0.0.zip.sha256
   ```

2. Unzip and move the app to Applications:

   ```bash
   ditto -xk TouchBarHUD-A1990-1.0.0.zip ~/Downloads
   mv ~/Downloads/"TouchBar HUD A1990.app" /Applications/
   open "/Applications/TouchBar HUD A1990.app"
   ```

3. **Quit the original TouchBar HUD and any other Touch Bar mirror app first.**
   Two apps both creating Apple's private Touch Bar simulator will conflict.

4. If Gatekeeper rejects the ad-hoc build, right-click the app → **Open**, or
   clear the quarantine attribute:

   ```bash
   xattr -dr com.apple.quarantine "/Applications/TouchBar HUD A1990.app"
   ```

5. The mirrored strip appears at the bottom edge of the built-in display with
   no gap. It reads the current macOS Touch Bar content.

Touch input on the physical Touch Bar does not need any permission. If you want
to click the on-screen mirror with the mouse, allow the app in
**System Settings → Privacy & Security → Accessibility**. The menu now calls
this **Enable mouse control (Accessibility)…**.

If a click is rejected, the app now shows a message with an **Open System
Settings** button. After granting Accessibility, the next click works without
restarting the app. Because this is an ad-hoc signed local build, replacing the
binary can make macOS treat the updated app as needing permission again; in that
case turn the **TouchBar HUD A1990** switch off and back on. The physical Touch
Bar continues to work whether or not this permission is granted.

Use the menu-bar icon to hide/show, align, set opacity, retry the Touch Bar
connection, enable **Start at login**, or quit. Option-Command-T toggles the
mirror manually.

## Important limitation

This cannot invent Touch Bar content that macOS is not rendering. In a
full-screen app or other situation where macOS emits a blank Touch Bar frame,
the mirror window now **stays present at the same size and position**, but its
content is correctly blank. A black strip means macOS rendered nothing, not
that the overlay disappeared or the app stopped.

If the whole menu-bar app says `TB!`, the private DFRFoundation Touch Bar stream
could not connect. Quit other mirror apps and use **Retry Touch Bar connection**.

## Files

- `build/TouchBar HUD A1990.app` — generated by `build.sh` (not committed)
- `dist/TouchBarHUD-A1990-1.0.0.zip` and `.sha256` — transfer package
- `Sources/` — Objective-C source
- `Tests/Tests.m` — regression checks
- `Tests/FullScreenHarness.m` — separate native window used for the live
  full-screen Space overlay check
- `Info.plist`, `main.m`, `build.sh`, `test.sh`, `package.sh`
- `LICENSE` — upstream MIT license

## Build, test, package

```bash
cd macos
./build.sh
./test.sh --headless
./test.sh
./package.sh
```

Build and test here:

- Host: M1 MacBookPro17,1, macOS 26.5.2, with Rosetta 2.
- Built x86_64 with `-Wall -Wextra -Werror`.
- `./test.sh --headless`: **64 checks passed**.
- `./test.sh`: **122 checks passed**.
- Graphical checks confirm the panel's screen-saver level and full-screen/all-
  Spaces flags, no 3-second auto-hide, persistence across blank/stopped stream
  frames, manual hide/show, the A1990 golden width, top-only corner masking,
  zero bottom bezel, bottom-flush placement, and fine alignment.
- **8-second live-stream run** (M1 under Rosetta): `stream_ready: true`,
  `hud_visible: true`, `auto_hide: false`, panel 1278 × 44 with `panel_bottom: 0`
  and `screen_visible_bottom: 0`. The M1 reports a 1004 × 30 source; the panel
  contains 1266 × 38 of mirror content with 6 pt above it.
- **Mouse-permission diagnostics** (M1 under Rosetta): the backend reported
  ready while `accessibility_trusted: false`; `mouse_input_enabled` correctly
  remained false until the permission is granted. The click path now re-checks
  permission on every press and offers the settings prompt when denied.
- **Real full-screen Space test** (M1 under Rosetta): a separate native window
  entered macOS full screen with `WINDOW_DID_ENTER_FULLSCREEN` and
  `FULLSCREEN_ACTIVE`. While it was frontmost, the HUD reported
  `hud_visible: true`, `on_active_space: true`, `occlusion_visible: 1`,
  `full_screen_auxiliary: 1`, `panel_level: 1000`, `panel_height: 44`,
  `panel_bottom: 0`, and `auto_hide: false`.

Not verified on an A1990 in this build session: the A1990's own DFRFoundation
stream and the physical width against the Touch Bar hardware. The upstream app
was verified on MacBookPro15,1 with macOS 15.7.9. After installing on the A1990,
check that the bar stays visible after 10 seconds and across entering/leaving a
full-screen app; use the 1 pt alignment controls if your specific panel's
visible strip is slightly different.

## Credit

Original TouchBar HUD and reverse-engineered DFRFoundation integration:
[Kevin Castillo / kebinbin/TouchBarHUD](https://github.com/kebinbin/TouchBarHUD),
MIT License. This is an unofficial local fork; it is not affiliated with Apple
or the upstream author.
