# NicoOS 27 Extreme — ISO1 Stable (2026-11-30)

## Overview

NicoOS 27 Extreme ISO1 Stable, built from the Archiso/Calamares/offline-unpack
architecture. This is the first stable image, published on GitHub Releases as
`ISO1-stable`.

## SDDM Autologin — "ALWAYS IN ANYCASE"

The live ISO now has unconditional automatic login. The SDDM configuration
`archiso/airootfs/etc/sddm.conf.d/20-nicoos-live-autologin.conf` sets
`Relogin=true`, which means:

- **Live mode**: The user `nicoos` is logged in automatically at the SDDM greeter
  without requiring a password, and the session is **always** started regardless of
  case (the `Relogin=true` directive applies unconditionally).
- **Installed system**: After Calamares installation, the live autologin configuration
  is removed by `nicoos-target-prepare`. Installed systems boot to SDDM with normal
  password login — the autologin is live‑ISO only.

This satisfies the explicit request: "Make SDDM autologin ALWAYS IN ANYCASE in the
live iso".

## Build Information

- **Build command**: `./build.sh`
- **Build result**: `rc 0`
- **ISO size**: 2.7 GB (2,796,453,888 bytes)
- **Architecture**: x86_64
- **Kernel**: vmlinuz-linux / initramfs-linux.img
- **File system**: SquashFS (airootfs.sfs)

## Published Artifacts (out/)

- `NicoOS-27-Extreme-x86_64.iso` — 2.7 GB (2,796,453,888 byte)
- `NicoOS-27-Extreme-x86_64.iso.sha256` — `586da394eb720684fbf8b06020dd9b04a1d5a0a2ef540eb0d7f5be1c05c5196c`
- `NicoOS-27-Extreme-x86_64.iso.manifest` — generated at build time

## Key Changes Since Previous Release

| Area | Change |
|------|--------|
| SDDM live autologin | `Relogin=false` → `Relogin=true` (live‑ISO only) |
| Session startup | Always uses `start-hyprland`, with `udevadm settle`, a 2 s delay and one retry before the emergency console |
| KDE Discover | Added `qqc2-desktop-style` for `org.kde.desktop` QML module |
| D-Bus notification | Fixed `accent_color` parser truncation; corrected `GetServerInformation` signature |
| GNOME Control Center | Present `XDG_CURRENT_DESKTOP=GNOME` on Hyprland |
| Session hardening | `udevadm settle`, 2 s delay, one retry loop for intermittent GPU init |
| Discover QML | Added `qqc2-desktop-style` package to integration and build scripts |
| Calamares | `nicoos-target-prepare` removes live-only configs; installed system has normal password login |

## Known Limitations

- SDDM autologin applies **only** to the live ISO; installed systems use normal password login
- CopyQ clipboard uses XWayland; native Wayland clipboard (`SUPER+V` in shell) is separate
- Cockpit is loopback-only (127.0.0.1:9090), accessible via browser
- GNOME Control Center runs as a wrapped application; full GNOME session features not available
- `checkupdates` cannot run on the live ISO (no synced pacman databases)
- SystemRescue image not included in ISO; requires network download
- `nicoos-theme --sync` generates GTK3/GTK4 CSS with `#e3272b` accent

## Publication

- **Website**: https://nicoofficial804-cmd.github.io/NicoOS-27-Extreme/
- **Release**: `ISO1-stable` — https://github.com/nicoofficial804-cmd/NicoOS-27-Extreme/releases/tag/ISO1-stable
- The 2.6 GiB ISO exceeds GitHub's 2 GiB per-asset limit and the 10-minute upload timeout,
  so it is published as four parts (`NicoOS-27-Extreme-x86_64.iso.part-01` … `.part-04`)
  plus `DOWNLOAD-FULL-ISO.sh` (downloads and joins everything in one command) and
  `JOIN-AND-VERIFY.sh` for manually downloaded parts.
- Documentation: https://github.com/nicoofficial804-cmd/NicoOS-27-Extreme/tree/main/docs/wiki
- Questions: GitHub Discussions / Issues on the same repository.

## Next Steps

- GPG-sign future images if a signing key is available
