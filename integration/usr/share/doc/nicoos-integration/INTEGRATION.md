# NicoOS integration layer

`nicoos-integration` contains only the NicoOS glue around upstream
applications: branded desktop entries, icons, wrapper commands, the session
D-Bus API, the non-privileged update checker and visual defaults. Upstream
applications keep their own binaries, configuration and licenses.

## Update checker

`nicoos-update-check.timer` runs `nicoos-update-check` at 09:00, 15:00 and
21:00 with a randomised delay. The check uses `checkupdates` from
`pacman-contrib`, which works on a temporary pacman database and never takes
the pacman transaction lock. It only sends a notification; installation is
always performed by the user through Octopi.

Inspect it manually with:

```sh
systemctl --user list-timers nicoos-update-check.timer
/usr/local/bin/nicoos-update-check --status
```

## Applications and packages

| NicoOS entry | Upstream | Native package management |
|---|---|---|
| NicoPackage Manager | Octopi | pacman GUI only |
| NicoUpdate | Octopi | opens the Octopi system-upgrade view |
| NicoStore | KDE Discover | Flatpak only; no PackageKit |

Other integrated applications are listed in
`/usr/share/doc/nicoos-integration/ATTRIBUTION.md`.

## API

The session D-Bus service is documented in
`/usr/share/doc/nicoos-integration/API.md`.
