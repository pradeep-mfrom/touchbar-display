# TouchBar Controls — Linux

A separate, native Linux app: an on-screen **control strip** for T2 MacBook Pro
users. It is designed for the A1990 whose Touch Bar display is dark but whose
keyboard and screen are usable, and for Linux users who want a permanent,
clickable row of Touch Bar-style controls.

![TouchBar Controls on Linux](preview.png)

This is **not a live mirror** of the physical Touch Bar. It does not capture the
OLED, read macOS's Touch Bar UI, or generate app-specific Touch Bar items. Linux
Touch Bar renderers such as tiny-dfr draw to the strip itself; this app instead
draws a fixed, dependable row on the main display and sends keys with XTest.

## Controls

- **esc** — sends Escape to the focused X11 window.
- **Fn** — switches between the control row and **F1–F12**. The selected Fn
  button is highlighted blue while the function row is visible.
- Control row — **symbol buttons** for brightness down/up (small/large sun),
  mute (speaker + cross), volume down/up (speaker + one/two waves), previous,
  play/pause, and next. The symbols are Cairo vector drawings built into the
  app, so they do not depend on an icon theme or icon font. **esc**, **Fn**, and
  **F1–F12** remain text keys.
- The symbol shapes use rounded line caps, firmer strokes, and rounded filled
  corners tuned toward macOS/SF-Symbols proportions. They are original drawings;
  no Apple artwork is bundled.
- **Right-click** the strip → **Quit TouchBar Controls**.
- The window is a non-focusable X11 dock, so clicking a control leaves focus on
  the application you were using. XTest then sends the key to that window.

## Linux requirements

- An **X11/Xorg session**. This app uses XTest and an X11 dock window. It does
  not work on GNOME Wayland; if it starts on Wayland it shows an explanation and
  exits. Log out and choose **Ubuntu on Xorg** (or another X11 session) at the
  login screen.
- Ubuntu 24.04 x86_64 was used for the build and tests. The `.deb` needs
  `libgtk-3-0t64` (or `libgtk-3-0`), `libxtst6`, `libx11-6`, and `libxext6`.
- No root permission is needed at runtime. No additional drivers are required:
  no Touch Bar kernel driver, no firmware change, and no display filter driver.

## Install

### Recommended: Debian package

```bash
sudo apt install ./touchbar-controls_1.0.2_amd64.deb
```

Launch **TouchBar Controls** from the application menu, or run:

```bash
touchbar-controls
```

Uninstall:

```bash
sudo apt remove touchbar-controls
```

### Standalone tarball

```bash
tar -xzf TouchBarControls-Linux-x86_64-1.0.2.tar.gz
cd TouchBarControls-Linux-x86_64-1.0.2
sudo ./install.sh
touchbar-controls
```

The standalone installer uses `/usr/local`; override it with
`PREFIX=/some/prefix sudo -E ./install.sh` if desired.

## Usage notes

- The bar is positioned at the bottom of the primary monitor's **work area**.
  That means it sits just above a visible taskbar or dock. If the bottom bar is
  auto-hidden or there is only a top panel, it sits at the raw bottom of the
  display, next to the bezel.
- The strip has rounded **top** corners, a 6-pixel top/side bezel, a flat bottom,
  and no shadow. It stays above normal windows.
- The width is the A1990's calibrated **2170 / 2880** of the display. On
  MacBookPro17,1 / Mac14,7 (A2338, M1/M2 13-inch) it automatically uses
  **2008 / 2560**, because those Touch Bars are a different size. The model is
  read from `/sys/class/dmi/id/product_name`; unknown machines fall back to the
  A1990 calibration.
- The Fn row is sticky until Fn is clicked again. It is a local app control and
  does not send an Fn key to the system.
- Brightness, media, and volume controls emit the standard XF86 keysyms
  (`XF86MonBrightnessUp/Down`, `XF86AudioMute`, `XF86AudioLowerVolume`,
  `XF86AudioRaiseVolume`, `XF86AudioPrev`, `XF86AudioPlay`,
  `XF86AudioNext`). Whether those actually change volume/brightness depends on
  the desktop's normal key handling (GNOME settings daemons, PipeWire/PulseAudio,
  or equivalent). The test harness confirms the keysym events are generated;
  it does not include an audio device.
- The app is single-instance. A second launch exits quietly.

### Start at login

For an Xorg session, copy the application entry into your autostart directory:

```bash
mkdir -p ~/.config/autostart
cp /usr/share/applications/touchbar-controls.desktop ~/.config/autostart/
```

## Build and test

On Ubuntu 24.04:

```bash
sudo apt install build-essential pkg-config libgtk-3-dev libxtst-dev \
    libxext-dev libx11-dev dpkg-deb
./build.sh
./package.sh
```

The host build was performed in an x86_64 Ubuntu 24.04 container with:

- `gcc -O2 -Wall -Wextra -Werror`
- GTK 3.24.41, XTest, XShape/Xext, Cairo, and Pango.

Runtime checks performed under Xvfb + Openbox:

- Window present at **1097 × 36** on a 1440 × 900 desktop, at the bottom
  (`+171+864`), with `_NET_WM_WINDOW_TYPE_DOCK` and the expected `ABOVE`,
  `SKIP_TASKBAR`, and `SKIP_PAGER` states.
- At `GDK_SCALE=2` on a 2880 × 1800 virtual display, the window is physically
  **2194 × 72** and still sits at the bottom.
- Rounded top corners were visually checked at both scales.
- The brightness/volume/media buttons are drawn as vector symbols; **esc**,
  **Fn**, and **F1–F12** remain text keys.
- Clicking **Esc** delivered `KeyPress`/`KeyRelease` for keysym `Escape` to an
  `xev` window.
- Clicking **Fn** switched to the 14-button row; **F1** delivered F1.
- Media-row clicks delivered `XF86MonBrightnessDown`, `XF86AudioMute`,
  `XF86AudioRaiseVolume`, and `XF86AudioNext`.
- Clicking the icon buttons on the final build again delivered
  `XF86MonBrightnessDown`, `XF86AudioMute`, and `XF86AudioPlay`; focus stayed
  on the test window.
- Focus remained on the `xev` window throughout.
- Right-click menu and single-instance locking were exercised.

Not yet tested on an actual A1990 running Linux, or on GNOME's Xorg session.
The X11 positioning and focus behavior can vary slightly by window manager.

## Files

- `src/main.c` — GTK 3 / Cairo / Xlib implementation
- `build.sh`, `package.sh`, `install.sh`
- `packaging/touchbar-controls.desktop`, `packaging/copyright`
- `assets/hicolor/` — application icons at six sizes
- `preview.png` — bar preview
- `LICENSE` — MIT

## License

MIT. See [LICENSE](LICENSE).
