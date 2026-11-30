# Installation

The ISO contains the full root filesystem. Calamares copies it to disk, so no packages
are downloaded during installation.

## Steps

1. Boot the ISO in UEFI or BIOS mode.
2. Start **Installa NicoOS 27 Extreme** (Calamares) from the desktop.
3. Choose language, timezone and keyboard (defaults: Italian, `it` / `pc105`).
4. Choose partitioning: *Erase disk*, *Install alongside* or *Manual*. Nothing is
   written without explicit confirmation. Default: 512 MiB FAT32 ESP at `/boot`,
   remainder ext4 at `/`.
5. Create the user. Minimum password length is 8 characters; a numeric PIN of 8+
   digits is accepted.
6. Review the summary and install.
7. The live squashfs is unpacked, live-only configuration is removed, GRUB is
   configured.
8. Reboot and remove the USB.

## Live credentials

User `nicoos`, password `nicoos` (serial console and sudo). The graphical session
autologins and does not ask for a password.

## First boot of the installed system

The installed system **does not** autologin. `nicoos-target-prepare` removes
`/etc/sddm.conf.d/20-nicoos-live-autologin.conf`, so SDDM shows a normal password
prompt.

## Requirements

- x86_64 CPU
- 4 GB RAM for the live session
- 20 GB free disk for installation

Full guide: [`docs/INSTALLATION-GUIDE.md`](https://github.com/nicoofficial804-cmd/NicoOS-27-Extreme/blob/main/docs/INSTALLATION-GUIDE.md)
