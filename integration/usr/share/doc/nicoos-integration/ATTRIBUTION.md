# Attribuzione upstream e licenze

NicoOS 27 Extreme integra i progetti seguenti **senza fork**. Il pacchetto
`nicoos-integration` contiene solo nomi, icone, file `.desktop`, wrapper,
configurazioni e un piccolo servizio D-Bus; ogni applicazione conserva il
proprio codice, le proprie funzioni e la propria licenza.

| Componente NicoOS | Upstream | Pacchetto Arch | Licenza upstream | Integrazione |
|---|---|---|---|---|
| NicoSettings | GNOME Control Center | `gnome-control-center` | GPL-2.0-or-later | wrapper, voce e tema |
| NicoUpdate | Arch package infrastructure + Octopi | `octopi`, `pacman-contrib` | GPL-2.0-or-later | wrapper, timer notifiche |
| NicoRollback | Timeshift / Btrfs Assistant | `timeshift`, `btrfs-assistant` | GPL-3.0-or-later / GPL-3.0-or-later | rilevamento file system |
| NicoStorage | GNOME Disk Usage Analyzer (Baobab) | `baobab` | GPL-2.0-or-later | wrapper, voce |
| NicoNetwork | NetworkManager + nm-connection-editor | `network-manager-applet`, `nm-connection-editor` | GPL-2.0-or-later | wrapper, voce |
| NicoLogs | KSystemLog | `ksystemlog` | GPL-2.0-or-later | wrapper, voce |
| NicoRecovery | SystemRescue | immagine ufficiale 13.03 | GPL-2.0-or-later | download verificato, voce GRUB |
| NicoStore | KDE Discover | `discover`, `flatpak` | GPL-2.0-or-later | solo Flatpak, wrapper |
| NicoPackage Manager | Octopi | `octopi` (AUR) | GPL-2.0-or-later | GUI pacman primaria |
| NicoFile | Dolphin | `dolphin` | GPL-2.0-or-later | wrapper, voce |
| NicoTerminal | WezTerm | `wezterm` | MIT | configurazione, voce |
| NicoBackup | Pika Backup | `pika-backup` | GPL-3.0-or-later | wrapper, voce |
| NicoWelcome | Archer (solo concetto) | — | GPL-3.0-or-later | wizard zenity originale, nessun codice Archer |
| NicoShare | LocalSend | `localsend` (AUR bin) | Apache-2.0 | wrapper, voce |
| NicoClipboard | CopyQ | `copyq` | GPL-3.0-or-later | wrapper, limiti storia |
| NicoTheme | nwg-look | `nwg-look` | GPL-3.0-only | sincronizzazione accento |
| NicoSecurity | Cockpit + firewalld | `cockpit`, `firewalld` | LGPL-2.1-or-later / GPL-2.0-or-later | solo loopback, wrapper |
| NicoHardware | HardInfo2 + Mission Center | `hardinfo2`, `mission-center` | GPL-2.0-or-later / GPL-3.0-only | due voci, wrapper |
| NicoOS API | D-Bus, XDG Portals/Desktop Entry | `python-gobject` | LGPL-2.1-or-later | servizio originale MIT |

## Note

- Le licenze sono quelle dichiarate dai pacchetti Arch/AUR al momento
  dell'integrazione; i file di licenza upstream restano installati dai
  rispettivi pacchetti in `/usr/share/licenses/`.
- `nicoos-integration` è distribuito con licenza MIT, come il resto
  dell'integrazione NicoOS.
- LocalSend viene impacchettato dal `.deb` ufficiale 1.19.0; nessun codice
  sorgente viene modificato. Il pacchetto locale si chiama `localsend` per
  rendere coerente il nome dell'app.
- Octopi viene compilato dal sorgente AUR 0.19.0-3 con `qt-sudo` 2.4.1; il
  pacchetto risultante è tracciato da pacman come `octopi`.
