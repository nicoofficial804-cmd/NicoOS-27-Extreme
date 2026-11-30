# NicoOS 27 Extreme — Installation Guide (ISO1 Stable)

## Quick Summary

NicoOS 27 Extreme is a complete, pre-built Arch Linux-based operating system.
The ISO contains the **full root file system** — no network installation is required
during setup. Calamares unpacks the live `squashfs` onto the target disk, producing
a bit-for-bit copy of the live environment on disk.

### Installation media

- **ISO**: `out/NicoOS-27-Extreme-x86_64.iso`
- **SHA-256**: `586da394eb720684fbf8b06020dd9b04a1d5a0a2ef540eb0d7f5be1c05c5196c`
- **Verify**: `sha256sum -c NicoOS-27-Extreme-x86_64.iso.sha256`
- **Download**: https://github.com/nicoofficial804-cmd/NicoOS-27-Extreme/releases/tag/ISO1-stable
  (the ISO ships as four parts; `DOWNLOAD-FULL-ISO.sh` downloads and joins them in one command, or run `JOIN-AND-VERIFY.sh` after a manual download)

### Boot media

- UEFI: systemd-boot (GPT, FAT32 EFI System Partition)
- BIOS/Legacy: SYSLINUX (MBR, ext4 boot partition)
- ISO label: `NICOOS_27`

## Installation Procedure

### Prerequisites

- A disposable virtual disk or real hardware with at least 20 GB free space
- ISO verified as above
- KVM acceleration preferred (faster), TCG works if KVM unavailable

### Step 1: Boot the live ISO

Boot from the ISO. The live environment starts with SDDM autologin for user
`nicoos` / password `nicoos` on the serial console. No password is required on the
graphical console because `Relogin=true` logs in automatically.

### Step 2: Start Calamares installer

The Calamares installer is accessible from the live desktop. It is the only
installer on the ISO — no separate text-mode installer is provided.

### Step 3: Partitioning

Calamares proposes a partitioning layout:

- **EFI system partition**: 512 MiB, FAT32, mounted at `/boot`
- **Root file system**: Remaining disk space, ext4 (default), mounted at `/`

The user must choose an explicit partitioning choice — no automatic selection is
pre-selected. The layouts "Clear disk", "Install next to", and "Manual" are all
available; nothing is done without explicit user confirmation.

### Step 4: User setup

- **Default username**: `nicoos`
- **Default shell**: `/usr/bin/zsh`
- **Password**: Must be at least 8 characters; `allowWeakPasswords: false` means
  any password shorter than the strength check is rejected. A numeric PIN like
  `32547681` is acceptable because the only enforced rule is `minLength: 8`.
- **Root password**: Set during installation (`setRootPassword: true`).

### Step 5: Confirm and install

The installer sequence is:

1. Welcome
2. Locale (default: Italian, with English, French, Spanish, German alternatives)
3. Keyboard (default: it, model: pc105, variant: none, Alt+Shift toggle)
4. **Partitioning** (explicit user choice — no pre-selection)
5. **User setup** (username, password, full name)
6. Summary
7. Install (unpackfs copies the live root filesystem)
8. Remove live-state artifacts (shellprocess@target-prepare removes live-only configs)
9. Bootloader configuration (GRUB for both UEFI and BIOS)
10. Finish

After installation, the machine reboots into the installed system. The SDDM
greeter no longer has `Relogin=true` — the user sees the password prompt and
must enter credentials to log in.

### Step 6: Post-install verification

- Log in to SDDM with the chosen user
- Hyprland session should start (same as live ISO, minus autologin)
- NicoOS shell, theming, and all 20 launcher entries are available
- Octopi is the primary GUI for pacman operations
- Discover manages Flatpak only (PackageKit not installed)

## Known Post-Install Behaviour

| Feature | Behaviour |
|---------|-----------|
| SDDM autologin | **Not present** after install; normal password login |
| Live-only configs | Removed by `nicoos-target-prepare` during install |
| `nicoos-update-check` timer | Still active (09:00, 15:00, 21:00); uses `checkupdates` on a temp database, no lock, no install |
| Cockpit | Loopback only (127.0.0.1:9090) |
| CopyQ | XWayland clipboard; native `SUPER+V` in shell still works |
| GNOME Control Center | Runs as wrapped application; full GNOME session not started |
| NicoStore | Flatpak only (Discover, no PackageKit) |
| Octopi | Primary and only GUI pacman interface |

## Troubleshooting

| Symptom | Likely cause | Fix |
|---------|-------------|-----|
| SDDM asks for password even on live ISO | `Relogin` config not applied (rare) | Verify `20-nicoos-live-autologin.conf` has `Relogin=true` |
| Hyprland fails to start | GPU not initialised in time | The session script waits for `udevadm settle` + 2 s + one retry |
| Calamares cannot proceed past partitioning | Disk too small or partition table unsupported | Minimum 20 GB; GPT for UEFI, MBR for BIOS legacy |
| Octopi cannot sync packages | Network not configured | Use nm-connection-editor (NicoNetwork) to connect before running Octopi |
| Discover shows no Flatpak remote | Flathub not added | First run of Discover adds Flathub user remote; or run `flatpak remote-add --user flathub https://flathub.org/repo/flathub.flatpakrepo` |
| `checkupdates` says "no database" | Live ISO, not installed | Expected; run after installation when pacman syncs |

## Verifying the Installled System

After reboot, you can verify the installed system from a serial console or guest
session:

```sh
# Check SDDM is running and offering password login
systemctl status sddm

# Check Hyprland session is active
pgrep -x Hyprland

# Check NicoOS packages are installed
pacman -Q nicoos-integration octopi

# Check the autologin config was removed
cat /etc/sddm.conf.d/20-nicoos-live-autologin.conf 2>/dev/null && echo "still present (unexpected)" || echo "removed (expected)"
```

## ISO Build Command (for developers)

```sh
./build.sh
```

This builds the ISO and publishes artifacts to `out/`.
