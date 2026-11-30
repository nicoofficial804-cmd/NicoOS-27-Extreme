# NicoRecovery — ambiente di recupero

NicoRecovery integra **SystemRescue** (https://www.system-rescue.org/), la
distribuzione di recupero Arch-based usata da NicoOS. L'immagine ufficiale
**13.03 amd64** non è inclusa nella ISO per non aggiungere 1,4 GB a ogni
installazione: viene scaricata su richiesta, verificata con SHA-256 e
registrata come voce separata nel menu GRUB.

## Uso

1. Apri **NicoRecovery** dal launcher.
2. Scegli **Scarica e installa SystemRescue (1,4 GB)**.
3. Dopo il download premi **Riavvia in SystemRescue**.

Il download avviene come utente nella cache; solo copia dell'immagine e
`grub-mkconfig` richiedono autenticazione (pkexec). La voce di avvio è
aggiunta in `/etc/grub.d/45_nicoos_recovery` e non cambia il sistema
predefinito.

## Verifica e limiti

- SHA-256 atteso: `b71b98ba6b92145524cb1a72206b9888a59861ad6fb05d127faf618ca0136891`.
- È supportato **GRUB** (il bootloader predefinito di NicoOS). Su un sistema
  avviato con systemd-boot il tool lo rileva e non modifica il bootloader:
  l'immagine resta disponibile in `/var/lib/nicoos/recovery/`.
- Il recupero è indipendente dal desktop: si sceglie la voce dal menu GRUB
  prima che SDDM/Hyprland partano.
- Dopo un aggiornamento di GRUB la voce viene rigenerata dal file in
  `/etc/grub.d/`; per rimuoverla usa **Rimuovi SystemRescue**.

## Diagnostica manuale dalla ISO NicoOS

Anche senza SystemRescue, la ISO NicoOS contiene `fsck.*`, `btrfs`, `xfs_repair`,
`cryptsetup`, `lvm`, `mdadm`, `smartmontools` e `memtest86+`. Dalla voce
“avvio dettagliato” si arriva a una TTY e si possono usare gli stessi
strumenti; la Shell di emergenza di NicoOS resta disponibile se il desktop
non parte.

## Attribuzione

SystemRescue è distribuito secondo la licenza GPL-2.0-or-later e aggrega
componenti di terze parti con le rispettive licenze. NicoOS non modifica
l'immagine: la scarica dal CDN ufficiale e ne verifica il checksum.
