# NicoOS 27 Extreme — Known Issues (Release Candidate)

## 1. SDDM Autologin — Live ISO Only
- **Status**: Resolved (intended behavior)
- The `Relogin=true` directive in `archiso/airootfs/etc/sddm.conf.d/20-nicoos-live-autologin.conf`
  applies **only** to the live ISO. After Calamares installation, `nicoos-target-prepare`
  removes the live autologin configuration. Installed systems boot to SDDM with normal
  password login. This is by design — the autologin is a live‑ISO feature.

## 2. CopyQ on Wayland
- **Status**: Known limitation
- CopyQ uses `QT_QPA_PLATFORM=xcb` (XWayland) for its server. The clipboard history
  is observable only while an XWayland window has focus. Native Wayland clipboard
  (`SUPER+V` in the NicoOS shell) is provided by `cliphist`/`wl-clipboard` and is
  separate from CopyQ.

## 3. Cockpit — Loopback Only
- **Status**: Known limitation
- Cockpit is bound to `127.0.0.1:9090` only. It is a local administration service,
  not intended for remote exposure. Access via `https://127.0.0.1:9090/` in a browser.

## 4. GNOME Control Center Dependencies
- **Status**: Known limitation
- `NicoSettings` wraps `gnome-control-center 51.2.1`. It includes full GNOME
  dependencies (gnome-shell, libs, etc.) even though NicoOS does not run a GNOME
  session. The application starts and functions on Hyprland/Wayland but depends on
  upstream GNOME libraries.

## 5. `checkupdates` — No Synced Pacman Databases
- **Status**: Known limitation / expected
- On the live ISO, `pacman -Dk` fails because sync databases are not populated.
  `checkupdates` is therefore skipped in the runtime test (see TEST-REPORT.md).
  After installation, the pacman databases are synced and `checkupdates` works
  normally.

## 6. NicoRecovery — SystemRescue Image Not Included
- **Status**: Known limitation
- The SystemRescue 13.03 image (≈1.4 GB) is not included in the ISO. The GRUB
  entry is generated, but the actual download requires network access. The entry
  uses `img_dev` and `img_loop` parameters for loopback loading.

## 7. NicoWelcome — System-Wide Settings
- **Status**: Known limitation
- `NicoWelcome` sets language and timezone via `pkexec`. The keyboard layout is
  applied to Hyprland through `hyprctl` and `~/.config/nicoos/keyboard-layout`.
  These changes are not persisted across a full system reboot without the live ISO
  environment.

## 8. NicoStore — No Native Packages Without PackageKit
- **Status**: Known limitation
- Without `packagekit` installed, NicoStore (via Discover) only shows Flatpak
  applications from Flathub. Native Arch packages are not displayed; use Octopi
  for native package management.

## 9. GNOME Control Center — Not a Full GNOME Session
- **Status**: Known limitation
- While `NicoSettings` wraps `gnome-control-center`, NicoOS does not start a GNOME
  session. The application runs on Hyprland/Wayland but may exhibit fallback
  behavior if GNOME-specific components are missing. All Control Center panels
  (display, audio, keyboard/mouse, network, Bluetooth, power, privacy, accessibility,
  users) are available because they are upstream GNOME packages.

## 10. Dolphin — Baloo Indexing
- **Status**: Known limitation
- Dolphin includes Baloo as an upstream dependency. Baloo indexing is not explicitly
  enabled or configured in NicoOS. File metadata features that depend on Baloo may
  be limited.

## 11. Smoke QEMU — Flakiness Note
- **Status**: Environmental
- The initial smoke test of the ISO (2026-11-29 build, 19:35) timed out with SDDM
  stuck on Xorg. The same `airootfs.sfs` re-assembled into a diagnostic ISO passed.
  The final build with 600 s timeout and journal forwarding passed consistently.
  This is classified as QEMU test flakiness, not a product defect.

## 12. CopyQ Clipboard Persistence
- **Status**: Known limitation
- CopyQ add/read passes in the runtime test, but the clipboard state is not
  persisted across QEMU restarts or session exits. The XWayland clipboard context
  is lost when the greeter session ends.
