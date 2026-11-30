# NicoOS 27 Extreme — rapporto di integrazione applicativa

Data: 29 novembre 2026. Questo documento registra le decisioni, i pacchetti,
i file, i servizi e le verifiche dell'integrazione delle 18 componenti
richieste. Le applicazioni upstream **non sono state forkate**: NicoOS
fornisce configurazione, packaging, wrapper, voci `.desktop`, icone e un
piccolo servizio D-Bus.

## 1. Applicazioni integrate

| Componente NicoOS | Upstream | Pacchetto | Note |
|---|---|---|---|
| NicoSettings | GNOME Control Center 51.2.1 | `gnome-control-center` | Tutti i pannelli upstream (display, audio, tastiera/mouse, rete, Bluetooth, alimentazione, privacy, accessibilità, utenti). |
| NicoUpdate | Arch package infrastructure + Octopi 0.19.0-3 | `octopi`, `pacman-contrib` | Vista `-sysupgrade`; timer utente `nicoos-update-check` con `checkupdates` (nessun lock pacman). |
| NicoRollback | Timeshift 26.11.2 + Btrfs Assistant 3.1.0 | `timeshift`, `btrfs-assistant` | Rilevamento a runtime: Btrfs → Btrfs Assistant, altri FS → Timeshift rsync. |
| NicoStorage | Baobab 50.0 | `baobab` | Analisi occupazione, cartelle, file grandi, file system. |
| NicoNetwork | NetworkManager 1.36 + nm-connection-editor | `network-manager-applet`, `nm-connection-editor` | Profili, Wi-Fi, Ethernet, IP, DNS, diagnostica. |
| NicoLogs | KSystemLog 26.08.3 | `ksystemlog` | Log di sistema, boot, servizi, journal, filtri e monitoraggio. |
| NicoRecovery | SystemRescue 13.03 | immagine ufficiale | Download SHA-256, voce GRUB separata, accessibile prima del desktop. |
| NicoStore | KDE Discover 6.8.3 | `discover`, `flatpak` | Solo Flatpak: PackageKit non è installato, quindi non tocca pacman. |
| NicoPackage Manager | Octopi 0.19.0-3 | `octopi`, `qt-sudo` | GUI pacman **primaria e obbligatoria**. |
| NicoFile | Dolphin 26.08.3 | `dolphin` | Schede, split view, anteprime, ricerca, unità rimovibili. |
| NicoTerminal | WezTerm (rolling) | `wezterm` | Terminale predefinito; config NicoOS con schede, pannelli, temi. |
| NicoBackup | Pika Backup 0.8.4 | `pika-backup` | Backup Borg, pianificazione, ripristino, cifratura, verifica. |
| NicoWelcome | concetto Archer | `zenity` | Wizard originale di primo accesso; nessun codice Archer copiato. |
| NicoShare | LocalSend 1.19.0 | `localsend` (AUR bin) | Scoperta dispositivi, trasferimenti locali, ricezione. |
| NicoClipboard | CopyQ 17.0.0 | `copyq` | Cronologia, ricerca, limiti; XWayland (vedi limiti). |
| NicoTheme | nwg-look 1.2.1 | `nwg-look` | Temi GTK, icone, cursori; sincronizzazione accento NicoOS. |
| NicoSecurity | Cockpit 373 + firewalld 2.5.2 | `cockpit`, `firewalld` | Cockpit solo 127.0.0.1; firewall-config; stato servizi. |
| NicoHardware | Mission Center 1.2.0 + HardInfo2 2.3.1 | `mission-center`, `hardinfo2` | Monitoraggio live e inventario/dispositivi/driver. |
| NicoOS API | D-Bus + XDG | `python-gobject` | Servizio di sessione `dev.nicoos.Api`. |

## 2. Pacchetti aggiunti alla build

Elenco in `archiso/packages.x86_64`:

`nicoos-integration`, `octopi`, `qt-sudo`, `localsend`,
`gnome-control-center`, `pacman-contrib`, `timeshift`, `btrfs-assistant`,
`baobab`, `network-manager-applet`, `nm-connection-editor`, `ksystemlog`,
`discover`, `flatpak`, `dolphin`, `wezterm`, `pika-backup`, `copyq`,
`nwg-look`, `cockpit`, `firewalld`, `nftables`, `hardinfo2`,
`mission-center`, `zenity`, `python-gobject`, `firefox`,
`xdg-desktop-portal-gtk`, `lm_sensors`, `pciutils`, `usbutils`, `dmidecode`.

I primi quattro arrivano dal repository locale `[nicoos]`; gli altri dai
repository Arch `extra`. `packagekit` è intenzionalmente assente.

Versioni verificate sui repository Arch al 29/11/2026: GNOME Control Center
51.2.1, Timeshift 26.11.2, Btrfs Assistant 3.1.0, Baobab 50.0, KSystemLog
26.08.3, Discover 6.8.3, Dolphin 26.08.3, WezTerm
20240203.110809.5046fc22.r869.g76b606ec5, Pika Backup 0.8.4, CopyQ 17.0.0,
nwg-look 1.2.1, Cockpit 373, firewalld 2.5.2, HardInfo2 2.3.1, Mission Center
1.2.0. Octopi 0.19.0-3 e Qt-Sudo 2.4.1 sono fissati nel passo AUR; LocalSend
1.19.0 è fissato al `.deb` ufficiale con SHA-256.

## 3. File creati e modificati

Creati:

- `integration/` — albero del pacchetto `nicoos-integration`:
  - 20 voci `.desktop` in `usr/local/share/applications`;
  - 20 wrapper in `usr/local/bin/nicoos-*`;
  - `usr/lib/nicoos/nicoos-api` e attivazione D-Bus;
  - unità utente `nicoos-update-check.{service,timer}`;
  - drop-in `cockpit.socket` solo loopback;
  - default GTK3/GTK4, KDE, WezTerm, `mimeapps.list`, `environment.d`;
  - documentazione `API.md`, `RECOVERY.md`, `ATTRIBUTION.md`.
- `tools/make-integration-assets.py` — genera 19 icone SVG deterministiche.
- `tools/check-integration.py` — validatore statico dell'integrazione.
- `build/steps/05-apps.sh` — build Qt-Sudo/Octopi/LocalSend.
- `build/steps/06-integration.sh` — pacchetto `nicoos-integration`.
- `docs/INTEGRATION-REPORT.md` — questo rapporto.

Modificati:

- `archiso/packages.x86_64`, `build.sh`, `build/steps/01-toolchain.sh`;
- `archiso/airootfs/root/customize_airootfs.sh`;
- `archiso/airootfs/etc/calamares/modules/services-systemd.conf`;
- `archiso/airootfs/usr/local/bin/nicoos-target-prepare`;
- `archiso/airootfs/usr/local/bin/nicoos-target-finalize`;
- `archiso/airootfs/usr/local/bin/nicoos-session`;
- `archiso/airootfs/etc/skel/.config/hypr/hyprland.lua`;
- `tools/check-profile.py`, `tools/smoke-test-iso.sh`,
  `.github/workflows/ci.yml`, `README.md`.

## 4. Servizi abilitati

Sistema:

- `cockpit.socket` (solo `127.0.0.1:9090`, drop-in NicoOS);
- `firewalld.service`;
- restano attivi SDDM, NetworkManager, Bluetooth, power-profiles-daemon,
  fstrim.timer e PipeWire/WirePlumber.

Utente:

- `nicoos-update-check.timer` (09:00, 15:00, 21:00, `Persistent=true`),
  abilitato globalmente in `/etc/systemd/user/default.target.wants` e incluso
  nel pacchetto.

Attivazione su richiesta: `dev.nicoos.Api` via D-Bus di sessione. CopyQ non
è avviato automaticamente (la shell NicoOS ha già `cliphist`/`wl-clipboard`).

## 5. Voci del launcher

NicoSettings, NicoUpdate, NicoPackage Manager (Octopi), NicoRollback,
NicoRollback (Btrfs), NicoStorage, NicoNetwork, NicoLogs, NicoRecovery,
NicoStore, NicoFile, NicoTerminal, NicoBackup, NicoWelcome, NicoShare,
NicoClipboard, NicoTheme, NicoSecurity, NicoHardware, NicoHardware Info.

Tutte sono in `/usr/local/share/applications` (precedenza XDG su
`/usr/share/applications`) e hanno `Icon=nicoos-*`, `X-NicoOS-App=true` e
categorie standard. La shell le indicizza con `AppIndexer`.

## 6. Compatibilità Wayland

- Shell, Hyprland, Dolphin, WezTerm, GNOME Control Center, Baobab, Pika,
  Discover, KSystemLog e Mission Center sono Wayland-native.
- `nm-connection-editor` e `nwg-look` sono GTK3 con backend Wayland.
- CopyQ usa `QT_QPA_PLATFORM=xcb` (XWayland) per il clipboard: la cronologia
  Wayland nativa resta `SUPER+V` della shell (`cliphist`).
- LocalSend usa Flutter/GTK con `GDK_BACKEND=wayland,x11`.
- Firefox usa `MOZ_ENABLE_WAYLAND=1`; Cockpit si apre nel browser locale.
- Nessuna dipendenza X11-only è stata introdotta in flussi core: XWayland è
  già parte del profilo.

## 7. Octopi e pacman

- Octopi è l'unica GUI pacman; `octopi.desktop` è brandizzata e ha
  `X-NicoOS-Primary-Pacman-GUI=true`.
- NicoUpdate apre `octopi -sysupgrade`; non esiste un secondo gestore.
- `nicoos-update-check` usa `checkupdates` su un database temporaneo, non
  prende il lock e non installa nulla.
- Discover non ha il backend PackageKit installato: gestisce solo Flatpak.
- `nicoos-target-prepare` marca Octopi e tutte le app come esplicitamente
  installate, così `pacman -Rs calamares` non le rimuove come dipendenze
  orfane.

## 8. Test eseguiti

| Test | Esito |
|---|---|
| `python3 tools/check-profile.py` | **OK** — profilo coerente (9 script, 3 voci UEFI, 3 unità, 5 lingue) |
| `python3 tools/check-integration.py` | **OK** — 20 componenti, 20 voci, 20 wrapper, 19 icone |
| `desktop-file-validate` su tutte le 20 voci | **OK** — nessun errore (solo hint/warning di categoria e keyword) |
| `bash -n` su wrapper e passi 05/06 | **OK** |
| Build `nicoos-integration` 27.0.0-1-any | **OK** — 30,36 KiB compresso; dipendenze e contenuto verificati |
| Contenuto pacchetto: voci, API, D-Bus, timer, drop-in Cockpit | **OK** |
| API `GetVersion` | **OK** — `27.0` |
| API `GetAppearance` | **OK** — accento `#e3272b`, `Papirus-Dark`, `DejaVu Sans` |
| API `ListApplications` | **OK** — JSON con le app XDG visibili |
| API `RegisterApplication` | **OK** — `true` su una voce di prova |
| `nicoos-theme --sync` | **OK** — genera CSS GTK3/GTK4 con accento |
| `nicoos-rollback --status` | **OK** — ext4 rilevato, backend Timeshift rsync |
| `nicoos-recovery --status` | **OK** — SystemRescue 13.03, immagine non ancora scaricata |
| `nicoos-security --status` | **OK** — stato firewall/Cockpit senza errori |
| `nicoos-welcome --check` | **OK** — 1 senza marcatore, 0 dopo il completamento |
| Build ISO completa e pubblicazione | **OK** — `./build.sh` rc 0; `mkarchiso` 2,7 GB (2666 MiB; 2.796.453.888 byte); kernel/initramfs e `airootfs.sfs` verificati |
| Smoke QEMU (KVM, 2 vCPU, 3 GB, timeout 600 s) | **OK** — `NICOOS_SMOKE: OK Hyprland e nicoos-shell avviati`; SDDM autologin → Hyprland → shell |
| `sha256sum -c` sull'artefatto pubblicato | **OK** — `eea50706237bb12fb2082eed728503c9ea210d03738252899b6cda8b703462be` |
| Contenuto ISO finale | **OK** — Octopi 0.19.0-3, shell, API, timer, autologin live e 24 elementi in `/home/nicoos` |

## 9. Test falliti, parziali e non eseguiti

### 9.1 Falliti

Il primo smoke della ISO del 29/11 (build delle 19:35) è scaduto con SDDM
fermo su Xorg. Lo stesso `airootfs.sfs` è stato riassemblato in una ISO di
diagnostica e ha superato il test; la build finale, con timeout di 600 s e
journal forwarding, è passata. Non è emerso un difetto deterministico del
prodotto: il caso resta classificato come flakiness del test QEMU, non come
integrazione fallita. Il test è stato inoltre reso più diagnostico e la
pulizia della cartella temporanea è stata corretta.

Nessun test statico o di packaging è fallito dopo le correzioni. In fase
iniziale sono stati corretti: un apice non escapato in `nicoos-recovery` e tre
categorie `.desktop` non registrate (`Backup`, `Recovery`), sostituite con
categorie standard e `X-NicoOS-Category`.

### 9.2 Non eseguiti o solo parziali

Il test QEMU verifica la catena di sessione e la presenza dei file
nell'immagine, non l'uso interattivo di ogni applicazione. Restano da provare
su VM o hardware reale:

- avvio di ogni singola applicazione integrata dal launcher;
- una transazione Octopi (installazione/rimozione) e il blocco pacman;
- installazione/aggiornamento Flatpak da Discover;
- Pika Backup (backup e ripristino) e Timeshift/Btrfs (snapshot reale);
- CopyQ (cronologia, ricerca, incolla) e persistenza dei temi tra sessioni;
- Wi-Fi/Bluetooth, sensori, batteria e sospensione su hardware reale;
- download e avvio di SystemRescue dalla voce GRUB;
- installazione Calamares su disco e primo avvio del sistema installato.

## 10. Limiti noti

- **CopyQ su Wayland**: usa XWayland; il clipboard è osservabile solo mentre
  una finestra XWayland ha il focus. La cronologia nativa Wayland resta
  `SUPER+V` della shell.
- **Cockpit**: solo loopback, richiede un browser (Firefox installato);
  è un servizio di amministrazione locale, non un'esposizione remota.
- **NicoRecovery**: l'immagine SystemRescue (1,4 GB) non è nella ISO; il primo
  setup richiede rete. La voce GRUB è supportata; su systemd-boot il tool
  rileva il bootloader e non lo modifica.
- **NicoWelcome**: imposta lingua/fuso a livello di sistema con `pkexec`; la
  tastiera viene applicata a Hyprland tramite `hyprctl` e
  `~/.config/nicoos/keyboard-layout`.
- **NicoStore**: senza PackageKit non mostra pacchetti nativi per scelta; per
  quelli si usa Octopi.
- **GNOME Control Center** dipende da `gnome-shell` e dalle librerie GNOME:
  non viene avviata una sessione GNOME, ma l'installazione include quelle
  dipendenze upstream.
- **NicoUpdate**: `checkupdates` richiede rete; il timer non installa nulla e
  non blocca Octopi.
- **Dolphin** include Baloo come dipendenza upstream; l'indicizzazione non è
  abilitata esplicitamente.
- **Smoke QEMU**: controlla la catena SDDM → Hyprland → nicoos-shell e i file
  dell'immagine; non sostituisce i test applicativi né l'hardware reale.

## 11. Lavoro rimasto

- Test su hardware reale di Wi-Fi/Bluetooth, sospensione, sensori, batteria,
  snapshot Btrfs e ripristino Timeshift.
- Provare in VM una transazione Octopi, un'operazione Flatpak e il blocco
  pacman durante un aggiornamento.
- Provare Pika Backup (backup/ripristino), CopyQ e la persistenza dei temi
  attraverso logout e riavvio.
- Verificare il boot SystemRescue dopo il download (la voce GRUB è generata
  con UUID root e parametri `img_dev`/`img_loop`).
- Eseguire Calamares su una VM vuota e verificare il primo avvio del sistema
  installato, senza autologin live.
- Valutare un profilo Flatpak preinstallato per NicoStore in una release
  successiva (oggi Flathub viene aggiunto al primo avvio per utente).
- Aggiungere traduzioni dei nomi/descrizioni `.desktop` per le lingue
  supportate oltre a italiano/inglese, se upstream non le fornisce.

## 12. Build e avvio

Comando eseguito:

```sh
env NICOOS_SMOKE_TEST=1 NICOOS_SMOKE_TIMEOUT=600 ./build.sh
```

Risultato: **rc 0**. `mkarchiso` ha prodotto una ISO da 2,7 GB
(2666 MiB; 2.796.453.888 byte), con kernel, initramfs e `airootfs.sfs` verificati.
Il test QEMU ha usato KVM, 2 vCPU, 3072 MB e timeout di 600 s; il marcatore
seriale ha riportato `NICOOS_SMOKE: OK Hyprland e nicoos-shell avviati`.
SDDM ha effettuato l'autologin dell'utente live, Hyprland ha avviato la
sessione Wayland e `nicoos-shell` è rimasta in esecuzione. Il greeter usa
Xorg, mentre la sessione utente è Wayland.

Artefatti pubblicati in `out/`:

- `NicoOS-27-Extreme-x86_64.iso` — 2,7 GB (2.796.453.888 byte);
- `NicoOS-27-Extreme-x86_64.iso.sha256` —
  `eea50706237bb12fb2082eed728503c9ea210d03738252899b6cda8b703462be`;
- `NicoOS-27-Extreme-x86_64.iso.manifest` — `built_at=2026-11-29T19:08:02Z`,
  `git_commit=09f585d71292`, `git_worktree=modificato`, `nicoos_shell=1.0.0`,
  `calamares=3.4.2-2`, `archiso=92-1`, `signed=no` (nessuna chiave GPG
  impostata).

`sha256sum -c NicoOS-27-Extreme-x86_64.iso.sha256` ha restituito `OK`. Il
contenuto della ISO finale include Octopi 0.19.0-3, `nicoos-shell`, l'API
D-Bus, il timer di NicoUpdate, il drop-in di autologin live, le 20 voci
`.desktop` e la home live popolata (24 elementi).
