#!/usr/bin/env python3
"""tools/check-integration.py — verifica il livello di integrazione NicoOS.

Controlla, senza compilare né toccare il sistema:
  * tutte le 18 componenti richieste e i pacchetti che le forniscono;
  * le voci .desktop, i nomi NicoOS, le icone e i wrapper Exec;
  * il servizio D-Bus e il timer NicoUpdate;
  * il vincolo Cockpit solo-loopback;
  * i pin delle build AUR (Octopi, Qt-Sudo, LocalSend);
  * l'attribuzione upstream.

Eseguito da ./build.sh e dalla CI. Exit 0 se coerente, 1 altrimenti.
"""

from __future__ import annotations

import configparser
import os
import py_compile
import re
import shlex
import subprocess
import sys
import tempfile
from pathlib import Path

PROJ = Path(__file__).resolve().parent.parent
INTEGRATION = PROJ / "integration"
APPS = INTEGRATION / "usr" / "local" / "share" / "applications"
BIN = INTEGRATION / "usr" / "local" / "bin"
ICONS = INTEGRATION / "usr" / "share" / "icons" / "hicolor" / "scalable" / "apps"
PACKAGES = PROJ / "archiso" / "packages.x86_64"

errors: list[str] = []
warnings: list[str] = []


def error(message: str) -> None:
    errors.append(message)


def warn(message: str) -> None:
    warnings.append(message)


def require(condition: bool, message: str) -> bool:
    if not condition:
        error(message)
    return condition


# Componente, pacchetti richiesti, voce .desktop, wrapper, icona.
COMPONENTS = [
    ("NicoSettings", ["gnome-control-center"], "org.gnome.Settings.desktop", "nicoos-settings", "nicoos-settings"),
    ("NicoUpdate", ["octopi", "pacman-contrib"], "nicoos-update.desktop", "nicoos-update", "nicoos-update"),
    ("NicoRollback", ["timeshift", "btrfs-assistant"], "timeshift-gtk.desktop", "nicoos-rollback", "nicoos-rollback"),
    ("NicoStorage", ["baobab"], "org.gnome.baobab.desktop", "nicoos-storage", "nicoos-storage"),
    ("NicoNetwork", ["network-manager-applet", "nm-connection-editor"], "nm-connection-editor.desktop", "nicoos-network", "nicoos-network"),
    ("NicoLogs", ["ksystemlog"], "org.kde.ksystemlog.desktop", "nicoos-logs", "nicoos-logs"),
    ("NicoRecovery", ["nicoos-integration"], "nicoos-recovery.desktop", "nicoos-recovery", "nicoos-recovery"),
    ("NicoStore", ["discover", "flatpak"], "org.kde.discover.desktop", "nicoos-store", "nicoos-store"),
    ("Octopi", ["octopi", "qt-sudo"], "octopi.desktop", "nicoos-packages", "nicoos-packages"),
    ("NicoFile", ["dolphin"], "org.kde.dolphin.desktop", "nicoos-file", "nicoos-file"),
    ("NicoTerminal", ["wezterm"], "org.wezfurlong.wezterm.desktop", "nicoos-terminal", "nicoos-terminal"),
    ("NicoBackup", ["pika-backup"], "org.gnome.World.PikaBackup.desktop", "nicoos-backup", "nicoos-backup"),
    ("NicoWelcome", ["zenity"], "nicoos-welcome.desktop", "nicoos-welcome", "nicoos-welcome"),
    ("NicoShare", ["localsend"], "localsend.desktop", "nicoos-share", "nicoos-share"),
    ("NicoClipboard", ["copyq"], "com.github.hluk.copyq.desktop", "nicoos-clipboard", "nicoos-clipboard"),
    ("NicoTheme", ["nwg-look"], "nwg-look.desktop", "nicoos-theme", "nicoos-theme"),
    ("NicoSecurity", ["cockpit", "firewalld"], "nicoos-security.desktop", "nicoos-security", "nicoos-security"),
    ("NicoHardware", ["hardinfo2", "mission-center"], "io.missioncenter.MissionCenter.desktop", "nicoos-hardware", "nicoos-hardware"),
    ("NicoHardware Info", ["hardinfo2"], "hardinfo2.desktop", "nicoos-hardware-info", "nicoos-hardware-info"),
    ("Btrfs Assistant", ["btrfs-assistant"], "btrfs-assistant.desktop", "btrfs-assistant", "nicoos-rollback"),
]

REQUIRED_PACKAGES = {
    "nicoos-integration", "octopi", "qt-sudo", "localsend",
    "gnome-control-center", "pacman-contrib", "timeshift", "btrfs-assistant",
    "baobab", "network-manager-applet", "nm-connection-editor", "ksystemlog",
    "discover", "qqc2-desktop-style", "flatpak", "dolphin", "wezterm", "pika-backup", "copyq",
    "nwg-look", "cockpit", "firewalld", "firewall-config", "hardinfo2", "mission-center",
    "zenity", "python-gobject", "firefox", "nftables",
}

EXPECTED_DESKTOP = {component[2] for component in COMPONENTS}


def read_packages() -> set[str]:
    names: set[str] = set()
    if not require(PACKAGES.is_file(), f"mancante: {PACKAGES.relative_to(PROJ)}"):
        return names
    for number, raw in enumerate(PACKAGES.read_text(encoding="utf-8").splitlines(), 1):
        name = raw.split("#", 1)[0].strip()
        if not name:
            continue
        if name in names:
            error(f"{PACKAGES.relative_to(PROJ)}:{number}: pacchetto duplicato: {name}")
        names.add(name)
    return names


def parse_desktop(path: Path) -> configparser.ConfigParser | None:
    parser = configparser.ConfigParser(interpolation=None, strict=False)
    parser.optionxform = str
    try:
        parser.read_string(path.read_text(encoding="utf-8"))
    except (configparser.Error, OSError) as exc:
        error(f"{path.relative_to(PROJ)}: desktop entry non valida: {exc}")
        return None
    if not parser.has_section("Desktop Entry"):
        error(f"{path.relative_to(PROJ)}: sezione [Desktop Entry] assente")
        return None
    return parser


def check_desktop(component: str, filename: str, wrapper: str, icon: str) -> None:
    path = APPS / filename
    if not require(path.is_file(), f"{component}: voce mancante {path.relative_to(PROJ)}"):
        return
    parser = parse_desktop(path)
    if parser is None:
        return
    section = parser["Desktop Entry"]
    if section.get("Type") != "Application":
        error(f"{filename}: Type deve essere Application")
    if not section.get("Name", "").startswith(("Nico", "Octopi", "Btrfs")):
        error(f"{filename}: Name non è brandizzato NicoOS: {section.get('Name')!r}")
    if section.get("NoDisplay", "").lower() == "true":
        error(f"{filename}: NoDisplay=true nasconde l'applicazione dal launcher")
    if section.get("X-NicoOS-App") != "true":
        error(f"{filename}: manca X-NicoOS-App=true")
    if section.get("Icon") != icon:
        error(f"{filename}: Icon={section.get('Icon')!r}, attesa {icon!r}")
    exec_line = section.get("Exec", "")
    try:
        argv = shlex.split(exec_line, posix=True)
    except ValueError:
        argv = []
    if not argv:
        error(f"{filename}: Exec assente o non interpretabile")
    else:
        program = argv[0]
        if program.startswith("nicoos-"):
            target = BIN / program
            if not require(target.is_file(), f"{filename}: wrapper inesistente: {target.relative_to(PROJ)}"):
                return
            if not os.access(target, os.X_OK):
                error(f"{target.relative_to(PROJ)}: non eseguibile")
            if not os.access(target, os.X_OK):
                return
        elif not shutil_which(program):
            warn(f"{filename}: Exec usa {program}, fornito dal pacchetto upstream")
    if section.get("TryExec") and section.get("TryExec") != exec_line.split()[0]:
        error(f"{filename}: TryExec incoerente con Exec")
    if not (ICONS / f"{icon}.svg").is_file():
        error(f"{filename}: icona mancante: {(ICONS / f'{icon}.svg').relative_to(PROJ)}")

    validator = shutil_which("desktop-file-validate")
    if validator:
        result = subprocess.run(
            [validator, str(path)], capture_output=True, text=True, check=False
        )
        output = result.stdout + result.stderr
        for line in output.splitlines():
            if "error:" in line:
                error(f"{filename}: {line.strip()}")
            elif line.strip():
                warn(f"{filename}: {line.strip()}")


def shutil_which(program: str) -> str | None:
    for directory in os.environ.get("PATH", "").split(os.pathsep):
        candidate = Path(directory) / program
        if candidate.is_file() and os.access(candidate, os.X_OK):
            return str(candidate)
    return None


def check_wrappers() -> None:
    scripts = sorted(BIN.glob("nicoos-*"))
    if not require(bool(scripts), f"{BIN.relative_to(PROJ)}: nessun wrapper"):
        return
    for script in scripts:
        if script.stat().st_size == 0:
            error(f"{script.relative_to(PROJ)}: file vuoto")
        if not os.access(script, os.X_OK):
            error(f"{script.relative_to(PROJ)}: non eseguibile")
        first = script.read_text(encoding="utf-8", errors="replace").splitlines()[:1]
        if not first or not first[0].startswith("#!"):
            error(f"{script.relative_to(PROJ)}: shebang mancante")
            continue
        result = subprocess.run(
            ["bash", "-n", str(script)], capture_output=True, text=True, check=False
        )
        if result.returncode != 0:
            error(f"{script.relative_to(PROJ)}: sintassi: {result.stderr.strip()}")


def check_units() -> None:
    unit_dir = INTEGRATION / "usr" / "lib" / "systemd" / "user"
    for name in ("nicoos-update-check.service", "nicoos-update-check.timer"):
        path = unit_dir / name
        parser = configparser.ConfigParser(interpolation=None, strict=False)
        parser.optionxform = str
        try:
            parser.read_string(path.read_text(encoding="utf-8"))
        except (OSError, configparser.Error) as exc:
            error(f"{path.relative_to(PROJ)}: unità non valida: {exc}")
            continue
        if not parser.has_section("Unit"):
            error(f"{path.relative_to(PROJ)}: sezione [Unit] assente")
        if name.endswith(".service"):
            if not parser.has_section("Service"):
                error(f"{path.relative_to(PROJ)}: sezione [Service] assente")
            command = parser.get("Service", "ExecStart", fallback="").split()
            if not command or command[0] != "/usr/local/bin/nicoos-update-check":
                error(f"{path.relative_to(PROJ)}: ExecStart inatteso")
    cockpit = INTEGRATION / "etc" / "systemd" / "system" / "cockpit.socket.d" / "10-nicoos-local.conf"
    text = cockpit.read_text(encoding="utf-8") if cockpit.is_file() else ""
    if "ListenStream=127.0.0.1:9090" not in text:
        error("Cockpit: manca ListenStream=127.0.0.1:9090")
    if re.search(r"^ListenStream=9090\s*$", text, re.M):
        error("Cockpit: il socket è ancora esposto su tutte le interfacce")


def check_api() -> None:
    script = INTEGRATION / "usr" / "lib" / "nicoos" / "nicoos-api"
    if not require(script.is_file(), "NicoOS API: servizio mancante"):
        return
    with tempfile.TemporaryDirectory() as tmp:
        try:
            py_compile.compile(str(script), cfile=str(Path(tmp) / "api.pyc"), doraise=True)
        except py_compile.PyCompileError as exc:
            error(f"NicoOS API: errore Python: {exc}")
    service = INTEGRATION / "usr" / "share" / "dbus-1" / "services" / "dev.nicoos.Api.service"
    text = service.read_text(encoding="utf-8") if service.is_file() else ""
    if "Name=dev.nicoos.Api" not in text or "Exec=/usr/lib/nicoos/nicoos-api" not in text:
        error("NicoOS API: file di attivazione D-Bus mancante o errato")
    source = script.read_text(encoding="utf-8") if script.is_file() else ""
    for method in ("ListApplications", "LaunchApplication", "RegisterApplication", "OpenSettings", "Notify", "GetAppearance"):
        if method not in source:
            error(f"NicoOS API: metodo {method} assente")


def check_build_inputs() -> None:
    step = PROJ / "build" / "steps" / "05-apps.sh"
    text = step.read_text(encoding="utf-8") if step.is_file() else ""
    for needle in (
        "OCTOPI_VERSION=0.19.0",
        "OCTOPI_PKGREL=3",
        "OCTOPI_SHA256=bf2f6e2ab6208a020fd34fa6d88eaad5268132c4e38369818fd74267c0c54525",
        "QTSUDO_VERSION=2.4.1",
        "QTSUDO_SHA256=00c880d41e2a29641516294386b07a485f4650b178f4ca12d17cf4dc18eff824",
        "LOCALSEND_VERSION=1.19.0",
        "LOCALSEND_PKGREL=2",
        "LOCALSEND_SHA256=f2cc2d1f8a2542799576e4c1cc61ed1f35c6a7dba2f375870e8500eab6fbfe66",
        "ALPM_OCTOPI_COMMIT=0ed2a8bd6b869f40683cf7a79727dc64d7da274e",
    ):
        if needle not in text:
            error(f"build/steps/05-apps.sh: pin mancante: {needle}")
    attribution = INTEGRATION / "usr" / "share" / "doc" / "nicoos-integration" / "ATTRIBUTION.md"
    attribution_text = attribution.read_text(encoding="utf-8") if attribution.is_file() else ""
    for upstream in (
        "GNOME Control Center", "Octopi", "Timeshift", "Btrfs Assistant", "Baobab",
        "NetworkManager", "KSystemLog", "SystemRescue", "Discover", "Dolphin",
        "WezTerm", "Pika Backup", "Archer", "LocalSend", "CopyQ", "nwg-look",
        "Cockpit", "firewalld", "HardInfo2", "Mission Center",
    ):
        if upstream not in attribution_text:
            error(f"ATTRIBUTION.md: manca {upstream}")


def main() -> int:
    packages = read_packages()
    for name in sorted(REQUIRED_PACKAGES):
        require(name in packages, f"packages.x86_64: manca '{name}'")
    if "packagekit" in packages:
        error("packages.x86_64: packagekit non deve essere installato (Discover solo Flatpak)")

    for component, _pkgs, desktop, wrapper, icon in COMPONENTS:
        check_desktop(component, desktop, wrapper, icon)

    present = {path.name for path in APPS.glob("*.desktop")}
    for missing in sorted(EXPECTED_DESKTOP - present):
        error(f"integrazione: voce attesa assente: {missing}")
    if len(present) != len(EXPECTED_DESKTOP):
        error(f"integrazione: {len(present)} voci .desktop, attese {len(EXPECTED_DESKTOP)}")

    check_wrappers()
    check_units()
    check_api()
    check_build_inputs()

    hypr = PROJ / "archiso" / "airootfs" / "etc" / "skel" / ".config" / "hypr" / "hyprland.lua"
    hypr_text = hypr.read_text(encoding="utf-8") if hypr.is_file() else ""
    if 'local terminal = "wezterm"' not in hypr_text:
        error("hyprland.lua: il terminale predefinito non è wezterm")
    if "nicoos-welcome --autostart" not in hypr_text:
        error("hyprland.lua: manca l'avvio una-tantum di NicoWelcome")

    for message in warnings:
        print(f"AVVISO: {message}", file=sys.stderr)
    if errors:
        print(f"Integrazione NON coerente ({len(errors)} problemi):", file=sys.stderr)
        for message in errors:
            print(f"  - {message}", file=sys.stderr)
        return 1
    print(
        f"Integrazione coerente: {len(COMPONENTS)} componenti, "
        f"{len(present)} voci desktop, {len(list(BIN.glob('nicoos-*')))} wrapper, "
        f"{len(list(ICONS.glob('nicoos-*.svg')))} icone"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
