# nicoos-integration

Albero sorgente del pacchetto `nicoos-integration` (MIT). Non contiene le
applicazioni: contiene il livello di integrazione che le rende un unico
ecosistema.

```
etc/environment.d/                     ambiente GTK/Wayland comune
etc/skel/.config/                      default GTK/KDE/WezTerm/mimeapps
etc/systemd/system/cockpit.socket.d/   Cockpit solo su 127.0.0.1
usr/lib/nicoos/nicoos-api              servizio D-Bus dev.nicoos.Api
usr/lib/systemd/user/                  timer NicoUpdate
usr/local/bin/nicoos-*                 wrapper e strumenti NicoOS
usr/local/share/applications/          voci .desktop con nomi e icone NicoOS
usr/share/dbus-1/services/             attivazione D-Bus dell'API
usr/share/doc/nicoos-integration/      API, recupero, attribuzione
usr/share/icons/hicolor/scalable/apps/ icone NicoOS generate
```

Le icone sono generate da `tools/make-integration-assets.py`; il pacchetto è
costruito da `build/steps/06-integration.sh` e pubblicato nel repository
locale `[nicoos]` usato da `mkarchiso`.
