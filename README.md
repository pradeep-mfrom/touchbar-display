# Touch Bar Display Tools

On-screen Touch Bar tools for Intel MacBook Pro models, collected in one
repository as three separate native applications.

<p align="center">
  <img src="macos/Resources/Logo.png" width="120" alt="TouchBar HUD logo">
</p>

| Platform | App | What it does |
|---|---|---|
| macOS | **TouchBar HUD A1990** | **True live mirror** of the current macOS Touch Bar at the bottom of the built-in display. Always visible, A1990-width, rounded top bezel, full-screen/Spaces safe. |
| Linux | **TouchBar Controls** | Native X11 **control strip** with **vector symbol icons**: Esc, Fn/media switch, F1–F12, brightness, volume and media keys. Not a mirror. |
| Windows | **TouchBar Controls** | Native Win32 **control strip** with the same vector symbol icons. Not a mirror. Built for Windows 10/11 x64. |

Only the macOS app is a true mirror. Linux and Windows do not expose a
compatible live Touch Bar capture API, so those apps deliberately present
themselves as working control strips rather than falsely claiming to be
mirrors. A true Linux mirror would be a tiny-dfr/compositor project; a true
Windows mirror would need Boot Camp driver-level work.

## Previews

| Linux (X11) | Windows (Win32, rendered under Wine) |
|---|---|
| <img src="linux/preview.png" width="600" alt="TouchBar Controls on Linux"> | <img src="windows/preview.png" width="600" alt="TouchBar Controls on Windows"> |

## Download and install

Prebuilt packages are included under each app's `dist/` directory.

### macOS

For the A1990 with a dead Touch Bar display but working touch input. The app
requires macOS 13+ on Intel x86_64. It is ad-hoc signed.

- Download `macos/dist/TouchBarHUD-A1990-1.0.0.zip`.
- Unzip and move **TouchBar HUD A1990.app** to Applications.
- If Gatekeeper blocks it: right-click the app → **Open**.
- Quit other Touch Bar mirror apps first.
- Enable Accessibility only if you want to click the mirror with the mouse.

The macOS app is a fork of
[Kevin Castillo's TouchBar HUD 0.5.2](https://github.com/kebinbin/TouchBarHUD)
and keeps its MIT license.

### Linux

Recommended on Ubuntu 24.04 x86_64:

```bash
sudo apt install ./linux/dist/touchbar-controls_1.0.2_amd64.deb
touchbar-controls
```

Or use `linux/dist/TouchBarControls-Linux-x86_64-1.0.2.tar.gz`.

The Linux app requires an **Xorg/X11 session**. Ubuntu's default Wayland
session is not supported by the app (it explains this and exits). Log out and
choose **Ubuntu on Xorg**. It automatically uses the A1990 width
(2170 / 2880) or A2338 width (2008 / 2560) on M1/M2 13-inch T2 Macs.

### Windows

- Download `windows/dist/TouchBarControls-Windows-x86_64-1.0.2.zip`.
- Unzip and run `TouchBarControls.exe`.
- The build is unsigned, so SmartScreen may require **More info → Run anyway**.
- Brightness uses WMI; volume/media/F keys use `SendInput`.

## Repository layout

```text
macos/     True macOS Touch Bar HUD (always visible)
linux/     Native X11 control strip, .deb and standalone tarball
windows/   Native Win32 control strip, prebuilt x64 zip
```

Each app directory has its own detailed README, source, build scripts, license
and prebuilt `dist/` packages.

Package checksums are in [`SHA256SUMS`](SHA256SUMS) at the repository root and in each app's `dist/` directory.

See [`CHANGELOG.md`](CHANGELOG.md) for the latest v1.0.2 icon-refinement update.

## Tests and status

- **macOS HUD:** builds as x86_64 and passes its 122-check test suite. Verified
  live on an M1 host under Rosetta, including a real full-screen Space overlay
  and 12-second persistence. Not yet verified on A1990 hardware in this build.
- **Linux:** built and tested at 1x and 2x scaling under Xvfb + Openbox. Esc/F1,
  Fn row switching, and media/brightness keysyms were delivered to a focused
  X11 test window. Installed and launched from the final `.deb`. Not yet tested
  on an actual A1990 Linux install or GNOME Xorg.
- **Windows:** cross-compiled with llvm-mingw and run under Wine. The final
  zip's EXE launched, Fn/menu interactions worked, and Escape/F1 reached a
  focused Win32 test window through `SendInput`. Brightness WMI and real
  Windows/Boot Camp hardware remain to be tested.

These are independent projects with no installer ties. The Linux and Windows
apps do not use Touch Bar firmware or kernel drivers and do not modify the
physical Touch Bar.

No additional drivers are required by these control strips. Linux uses XTest
under Xorg; Windows uses SendInput for keys and WMI for brightness. A true
mirror would require driver-level Touch Bar capture and is not part of these
control-strip apps.

The Linux and Windows symbols are original vector drawings tuned for a
macOS/SF-Symbols-like weight and roundness. Apple's SF Symbols artwork itself is
not included or redistributed.

## License

MIT. The macOS app retains the upstream TouchBar HUD MIT license and credit;
see the per-app `LICENSE` files.
