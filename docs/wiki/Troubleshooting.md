# Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| SDDM asks for a password on the live ISO | Live config not applied | Check `/etc/sddm.conf.d/20-nicoos-live-autologin.conf` contains `Relogin=true` |
| Hyprland does not start | GPU not initialised in time | The session waits for udev, delays 2 s and retries once; use the emergency console if it still fails |
| Calamares cannot partition | Disk too small or wrong partition table | At least 20 GB; GPT for UEFI, MBR for BIOS |
| Octopi cannot sync | Network not configured | Connect with NicoNetwork / nm-connection-editor first |
| Discover shows no Flatpak remote | Flathub missing | `flatpak remote-add --user flathub https://flathub.org/repo/flathub.flatpakrepo` |
| `checkupdates` reports no database | Running on live media | Expected; it works after installation |
| CopyQ history is empty | XWayland focus | CopyQ uses the X11 clipboard; native Wayland clipboard is `SUPER+V` in the shell |
| Cockpit unreachable from another machine | Loopback-only bind | Open `https://127.0.0.1:9090/` locally; it is not exposed to the network |
| Joining the ISO fails | Missing part or wrong order | Use all `part-*` files and `JOIN-AND-VERIFY.sh` from the same release |
| Checksum mismatch | Corrupted or incomplete download | Re-download all four parts and verify again |

## Collecting logs

```sh
journalctl -b -u sddm
journalctl -b --no-pager | tail -200
hyprctl version
hyprctl monitors
systemctl --user status
```

Attach the relevant output when opening an issue, together with the ISO version
(ISO1 Stable), SHA-256 and hardware or VM configuration.
