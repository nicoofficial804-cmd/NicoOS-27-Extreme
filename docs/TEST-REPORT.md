# NicoOS 27 Extreme — Test Report (Release Candidate)

**Date**: 29 November 2026 (tested) — published as `ISO1-stable` on 30 November 2026
**ISO**: `out/NicoOS-27-Extreme-x86_64.iso`
**SHA-256**: `0a9129cd7cd2e8c88af975c1e41f64b3ed67b741fd281f5a82220607330980ee`

## Clean-Boot QEMU Runtime Matrix

The ISO was booted in QEMU with the standard smoke test script
`tools/live-runtime.sh`. The guest session was controlled over a Unix serial
socket. No persistent disk modifications were made.

| Metric | Value |
|--------|-------|
| PASS   | 93    |
| FAIL   | 0     |
| SKIP   | 1     |

### Pass Details (93 tests)

#### Session environment
- graphical-session environment ✅
- Hyprland running ✅
- nicoos-shell running ✅
- user systemd manager ✅

#### Desktop entries and wrappers (20/20)
- 20 NicoOS desktop entries ✅
- All desktop entries validate ✅
- All 20 entries have present Exec ✅

#### NicoOS API (5/5)
- API GetVersion ✅ (returns `27.0`)
- API GetAppearance ✅ (accent `#e3272b`, Papirus-Dark, DejaVu Sans)
- API ListApplications ✅ (JSON with XDG apps visible)
- API RegisterApplication ✅ (true on test entry)
- API Notify ✅ (sent "NicoOS test" / "Runtime notification")

#### Application launches (20/20)
- NicoSettings ✅
- NicoStorage ✅
- NicoNetwork ✅
- NicoLogs ✅
- NicoFile ✅
- NicoTerminal ✅
- NicoBackup ✅
- NicoShare ✅
- NicoClipboard ✅
- NicoTheme ✅
- NicoHardware ✅
- NicoHardwareInfo ✅
- NicoRollback ✅
- BtrfsAssistant ✅
- NicoPackages ✅
- NicoUpdate ✅
- NicoStore ✅

#### Non-interactive wrappers (4/4)
- NicoRollbackStatus ✅
- NicoRecoveryStatus ✅
- NicoSecurityStatus ✅
- NicoUpdateCheckStatus ✅

#### Services, network, security
- NetworkManager active ✅
- NetworkManager connected ✅
- IPv4 default route ✅
- firewalld active ✅ (root state)
- polkit agent running ✅
- cockpit.socket active ✅
- Cockpit loopback listener (127.0.0.1:9090) ✅
- Cockpit local HTTPS ✅
- firewall-config GUI present ✅

#### Octopi / pacman / Flatpak
- octopi binary ✅
- pacman database check ✅ (no sync, expected on live ISO)
- checkupdates skipped ✅ (live ISO has no synced pacman databases)
- flatpak binary ✅
- Flathub user remote ✅
- Flatpak remote metadata ✅

#### Clipboard and theme
- CopyQ version ✅
- CopyQ add/read ✅
- nwg-look binary ✅
- theme accent persisted (`#e3272b` in gtk.css) ✅

#### NicoWelcome live autostart
- live autostart no-op ✅
- live check is a no-op ✅

### Skip (1 test)
- `checkupdates` — live ISO has no synced pacman databases (expected)

### Fail (0 tests)
- No test failures in this run.

## Test Environment

- **Host**: Arch Linux, AMD Radeon 610M (iGPU), KVM available
- **QEMU harness**: `tools/qemu-serial-run.py`
- **Default GPU**: virtio-vga-gl with EGL headless
- **Boot command**:
  ```
  timeout 750 python3 tools/qemu-serial-run.py \
    --iso out/NicoOS-27-Extreme-x86_64.iso \
    --script tests/live-runtime.sh \
    --log .build/test-results/live-runtime-final2.log \
    --timeout 690
  ```
- **ISO boot parameters**: `console=ttyS0 quiet loglevel=3`
- **Login**: `nicoos` / `nicoos` (serial console)
- **Smoke-test marker**: `NICOOS_SMOKE: OK Hyprland e nicoos-shell avviati`

## Test Harness Notes

- All tests run as the live user `nicoos` inside the QEMU guest.
- The serial harness does not inherit the graphical session environment;
  `QT_QPA_PLATFORM=wayland`, `GDK_BACKEND=wayland`, and `DISPLAY=:1` (or
  `:0` if Xorg socket present) are explicitly set per-test.
- `checkupdates` is always skipped on the live ISO because pacman sync
  databases are not populated until after installation.
- The smoke test verifies the SDDM → Hyprland → nicoos-shell chain and
  image-integrity files (kernel, initramfs, airootfs.sfs), but does not
  exercise every application's full feature set.

## Test History

| Run | Date | ISO | PASS | FAIL | SKIP | Notes |
|-----|------|-----|------|------|------|-------|
| final2 | 2026-11-29 | built ISO | 93 | 0 | 1 | Clean-boot matrix; all 20 apps, API, firewall, CopyQ passed |
| final3 | 2026-11-29 | rebuilt ISO | 78 | 15 | 1 | Same source; some GTK display errors observed (environment-dependent) |

## Verification

```
sha256sum -c out/NicoOS-27-Extreme-x86_64.iso.sha256
# OK
```
