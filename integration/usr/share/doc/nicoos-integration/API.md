# NicoOS API — D-Bus di sessione

NicoOS API è un livello documentato sopra gli standard freedesktop, non un
sostituto: le applicazioni restano registrate con file `.desktop`, le
notifiche restano `org.freedesktop.Notifications`, l'avvio usa
`Gio.AppInfo`/XDG e i temi restano GTK/KDE.

| Campo | Valore |
|---|---|
| Bus | sessione (`$DBUS_SESSION_BUS_ADDRESS`) |
| Nome | `dev.nicoos.Api` |
| Oggetto | `/dev/nicoos/Api` |
| Interfaccia | `dev.nicoos.Api` |
| Attivazione | `/usr/share/dbus-1/services/dev.nicoos.Api.service` |
| Implementazione | `/usr/lib/nicoos/nicoos-api` (Python 3 + PyGObject) |
| Privilegi | nessuno: solo API di sessione dell'utente |

## Metodi

| Metodo | Firma | Descrizione |
|---|---|---|
| `GetVersion` | `() → s` | Versione dell'API (`27.0`). |
| `ListApplications` | `() → s` | JSON con `id`, `name`, `comment`, `icon` delle app XDG visibili. |
| `LaunchApplication` | `(s) → b` | Avvia per id desktop o nome visualizzato. |
| `RegisterApplication` | `(s) → b` | Verifica un file `.desktop` e lo registra tramite XDG. |
| `OpenSettings` | `(s) → b` | Apre un pannello di NicoSettings (display, audio, network, …). |
| `Notify` | `(s s) → u` | Invia una notifica al servizio freedesktop e restituisce l'id. |
| `GetAppearance` | `() → s` | JSON con accento, tema icone, font e tema GTK correnti. |

## Esempi

```bash
gdbus call --session --dest dev.nicoos.Api \
  --object-path /dev/nicoos/Api --method dev.nicoos.Api.GetVersion

gdbus call --session --dest dev.nicoos.Api \
  --object-path /dev/nicoos/Api --method dev.nicoos.Api.OpenSettings display

gdbus call --session --dest dev.nicoos.Api \
  --object-path /dev/nicoos/Api --method dev.nicoos.Api.Notify \
  "NicoOS" "Backup completato"
```

## Permessi e sicurezza

Il servizio gira nel bus di sessione, non su quello di sistema, e non espone
metodi privilegiati. Le operazioni che richiedono root (firewall, snapshot,
installazione pacchetti) restano nelle applicazioni dedicate e passano da
polkit/pacman come sempre. Non esiste un listener di rete.
