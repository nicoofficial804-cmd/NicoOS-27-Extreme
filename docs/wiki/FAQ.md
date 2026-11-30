# FAQ

### Does the live ISO ask for a password?

No. SDDM autologins the user `nicoos`. The live drop-in sets `Relogin=true`, so the
automatic login also happens again after a logout or session exit.

### Does the installed system autologin?

No. Calamares removes the live-only autologin configuration, so the installed system
always asks for credentials.

### What are the live credentials?

User `nicoos`, password `nicoos`. They work on the serial console and for `sudo`.

### Why is the ISO split into parts?

The ISO is 2.6 GiB and GitHub limits each release asset to 2 GiB. Download all four
parts, then run `DOWNLOAD-FULL-ISO.sh` (or `JOIN-AND-VERIFY.sh`) and check the SHA-256.
`DOWNLOAD-FULL-ISO.sh` fetches the parts for you and produces the complete `.iso`.

### Which package manager should I use?

Octopi is the only graphical pacman interface. KDE Discover is Flatpak-only because
PackageKit is intentionally not installed.

### How much disk space do I need?

At least 20 GB free. The installer erases the disk you select.

### Is the ISO signed?

ISO1 Stable is not GPG-signed (no signing key was configured). Verify the published
SHA-256 instead.

### Where do I ask a question?

GitHub Discussions: https://github.com/nicoofficial804-cmd/NicoOS-27-Extreme/discussions

Use Issues for reproducible defects.

### The desktop did not start. What now?

The session waits for udev, adds a 2 s delay and retries once. If Hyprland still fails,
a TTY emergency console is provided. Check `journalctl -b -u sddm` and
`systemctl status sddm`.
