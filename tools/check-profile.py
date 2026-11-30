#!/usr/bin/env python3
"""tools/check-profile.py — verifica di coerenza del profilo NicoOS.

Controlla ciò che una build non scoprirebbe se non a metà lavoro (o, peggio,
solo sulla macchina dell'utente): configurazioni Calamares referenziate ma
inesistenti, script di sistema mancanti, pacchetti duplicati, permessi del
profilo che puntano a file assenti, ISO label troppo lunga per ISO9660.

Viene eseguito da `./build.sh --check` (e quindi prima di ogni build) e dalla
CI. Non compila nulla e non tocca file: legge soltanto.

Uscita: 0 se il profilo è coerente, 1 con l'elenco dei problemi altrimenti.
"""

from __future__ import annotations

import configparser
import json
import re
import sys
from pathlib import Path

PROJ = Path(__file__).resolve().parent.parent
PROFILE = PROJ / "archiso"
AIROOT = PROFILE / "airootfs"
CALAMARES = AIROOT / "etc" / "calamares"

errors: list[str] = []
warnings: list[str] = []


def rel(path: Path) -> str:
    try:
        return str(path.relative_to(PROJ))
    except ValueError:
        return str(path)


def error(message: str) -> None:
    errors.append(message)


def warn(message: str) -> None:
    warnings.append(message)


def require(condition: bool, message: str) -> bool:
    if not condition:
        error(message)
    return condition


def read(path: Path) -> str:
    try:
        return path.read_text(encoding="utf-8")
    except OSError as exc:
        error(f"{rel(path)}: impossibile leggere il file ({exc.strerror})")
        return ""


# ---------------------------------------------------------------------------
# 1. YAML di Calamares: devono essere interpretabili
# ---------------------------------------------------------------------------
try:
    import yaml  # type: ignore[import-not-found]
except ImportError:
    yaml = None
    warn(
        "PyYAML assente: la sintassi degli YAML di Calamares non viene verificata "
        "(sull'host: pacchetto python-yaml)"
    )

if yaml is not None:
    yaml_files = sorted(CALAMARES.rglob("*.conf")) + sorted(CALAMARES.rglob("*.desc"))
    for path in yaml_files:
        try:
            yaml.safe_load(read(path))
        except yaml.YAMLError as exc:
            detail = str(exc).replace("\n", " ")
            error(f"{rel(path)}: YAML non valido: {detail}")
    if not yaml_files:
        error(f"{rel(CALAMARES)}: nessuna configurazione Calamares trovata")

# ---------------------------------------------------------------------------
# 2. settings.conf: istanze, moduli e script referenziati
# ---------------------------------------------------------------------------
settings = CALAMARES / "settings.conf"
if require(settings.is_file(), f"{rel(settings)} mancante"):
    text = read(settings)

    instances = dict(re.findall(r"^\s+-\s+id:\s*(\S+)\s*\n\s+module:\s*(\S+)", text, re.M))
    instance_configs = dict(
        re.findall(r"^\s+-\s+id:\s*(\S+)\s*\n\s+module:\s*\S+\s*\n\s+config:\s*(\S+)", text, re.M)
    )
    for instance_id, config_name in instance_configs.items():
        config_path = CALAMARES / "modules" / config_name
        require(
            config_path.is_file(),
            f"{rel(settings)}: l'istanza '{instance_id}' usa {config_name}, che non esiste in "
            f"{rel(CALAMARES / 'modules')}",
        )
        if config_path.is_file():
            config_text = read(config_path)
            for command in re.findall(r"^\s+-\s+command:\s*\"?([^\"\n]+)\"?\s*$", config_text, re.M):
                target = AIROOT / command.lstrip("/")
                require(
                    target.is_file(),
                    f"{rel(config_path)}: comando inesistente nell'immagine: {command}",
                )

    sequence_ids = set(re.findall(r"^\s+-\s+([A-Za-z0-9_-]+)@([A-Za-z0-9_-]+)\s*$", text, re.M))
    for module, instance_id in re.findall(
        r"^\s+-\s+([A-Za-z0-9_-]+)@([A-Za-z0-9_-]+)\s*$", text, re.M
    ):
        require(
            module in instances or instance_id in instances,
            f"{rel(settings)}: la sequenza usa l'istanza '{module}@{instance_id}', "
            "che non è dichiarata in instances",
        )

    branding = re.search(r"^branding:\s*(\S+)\s*$", text, re.M)
    if require(branding is not None, f"{rel(settings)}: chiave 'branding' assente"):
        branding_dir = CALAMARES / "branding" / branding.group(1)  # type: ignore[union-attr]
        require(
            (branding_dir / "branding.desc").is_file(),
            f"{rel(settings)}: branding '{branding.group(1)}' senza {rel(branding_dir / 'branding.desc')}",  # type: ignore[union-attr]
        )

# ---------------------------------------------------------------------------
# 3. Pacchetti dell'immagine
# ---------------------------------------------------------------------------
packages_file = PROFILE / "packages.x86_64"
if require(packages_file.is_file(), f"{rel(packages_file)} mancante"):
    seen: dict[str, int] = {}
    valid_name = re.compile(r"^[a-z0-9][a-z0-9@._+-]*$")
    for number, raw in enumerate(read(packages_file).splitlines(), start=1):
        name = raw.split("#", 1)[0].strip()
        if not name:
            continue
        if not valid_name.match(name):
            error(f"{rel(packages_file)}:{number}: nome di pacchetto non valido: {name!r}")
        if name in seen:
            error(f"{rel(packages_file)}:{number}: '{name}' elencato più volte")
        else:
            seen[name] = number
    for required_pkg in ("base", "linux", "sddm", "hyprland", "plymouth", "calamares", "nicoos-integration"):
        require(required_pkg in seen, f"{rel(packages_file)}: manca il pacchetto '{required_pkg}'")

# ---------------------------------------------------------------------------
# 4. profiledef.sh: identità della ISO e permessi dichiarati
# ---------------------------------------------------------------------------
profiledef = PROFILE / "profiledef.sh"
if require(profiledef.is_file(), f"{rel(profiledef)} mancante"):
    text = read(profiledef)
    values = dict(re.findall(r'^(iso_name|iso_label|iso_version|iso_publisher)="([^"]*)"', text, re.M))
    for key in ("iso_name", "iso_label", "iso_version"):
        require(key in values, f"{rel(profiledef)}: variabile {key} assente")
    if "iso_label" in values:
        label = values["iso_label"]
        require(
            len(label) <= 32,
            f"{rel(profiledef)}: iso_label '{label}' supera i 32 caratteri di ISO9660",
        )
    if "iso_version" in values:
        require(
            re.fullmatch(r"[0-9][0-9.]*", values["iso_version"]) is not None,
            f"{rel(profiledef)}: iso_version '{values['iso_version']}' non è una versione valida",
        )

    for path, mode in re.findall(r'\["(/[^"]*)"\]="([0-9]+:[0-9]+:[0-7]+)"', text):
        target = AIROOT / path.lstrip("/")
        require(
            target.exists(),
            f"{rel(profiledef)}: file_permissions dichiara {path}, assente da {rel(AIROOT)}",
        )
        if target.is_file():
            require(
                mode.split(":")[2] == "755" or not path.startswith("/usr/local/bin/"),
                f"{rel(profiledef)}: {path} dovrebbe essere eseguibile (permessi {mode})",
            )

# ---------------------------------------------------------------------------
# 5. Template di pacman per la build
# ---------------------------------------------------------------------------
pacman_template = PROFILE / "pacman.conf.in"
if require(pacman_template.is_file(), f"{rel(pacman_template)} mancante"):
    template = read(pacman_template)
    require(
        "@NICOOS_REPO@" in template,
        f"{rel(pacman_template)}: segnaposto @NICOOS_REPO@ assente",
    )
    require(
        re.search(r"^\[nicoos\]\s*$", template, re.M) is not None,
        f"{rel(pacman_template)}: sezione [nicoos] assente",
    )

# ---------------------------------------------------------------------------
# 6. Voci di avvio
# ---------------------------------------------------------------------------
entries = sorted((PROFILE / "efiboot" / "loader" / "entries").glob("*.conf"))
if require(bool(entries), "archiso/efiboot/loader/entries: nessuna voce UEFI"):
    for entry in entries:
        text = read(entry)
        require(
            re.search(r"^title\s+\S", text, re.M) is not None,
            f"{rel(entry)}: chiave 'title' assente",
        )
        # Una voce avvia un kernel (linux + initrd + options) oppure un
        # binario EFI autonomo, come memtest86+.
        if re.search(r"^linux\s+\S", text, re.M) is not None:
            for key in ("initrd", "options"):
                require(
                    re.search(rf"^{key}\s+\S", text, re.M) is not None,
                    f"{rel(entry)}: voce del kernel senza la chiave '{key}'",
                )
        else:
            require(
                re.search(r"^efi\s+\S", text, re.M) is not None,
                f"{rel(entry)}: né una voce del kernel (linux/initrd/options) né un binario EFI",
            )

for config in ("syslinux.cfg",):
    path = PROFILE / "syslinux" / config
    if require(path.is_file(), f"{rel(path)} mancante"):
        text = read(path)
        for include in re.findall(r"^INCLUDE\s+(\S+)", text, re.M):
            require(
                (PROFILE / "syslinux" / include).is_file(),
                f"{rel(path)}: INCLUDE {include} inesistente",
            )

# ---------------------------------------------------------------------------
# 7. Script dell'immagine: devono essere leggibili e non vuoti
# ---------------------------------------------------------------------------
bin_dir = AIROOT / "usr" / "local" / "bin"
scripts = sorted(bin_dir.glob("*"))
if require(bool(scripts), f"{rel(bin_dir)}: nessuno script di sistema"):
    for script in scripts:
        if script.is_file() and script.stat().st_size == 0:
            error(f"{rel(script)}: script vuoto")

# ---------------------------------------------------------------------------
# 8. Unità systemd dell'immagine: sezioni presenti e comandi esistenti
# ---------------------------------------------------------------------------
# I permessi di esecuzione non si controllano qui: file_permissions di
# profiledef.sh (e customize_airootfs.sh) li impostano nell'immagine, quindi il
# bit nel repository non è significativo.
systemd_dir = AIROOT / "etc" / "systemd" / "system"
units = sorted(systemd_dir.glob("*.service")) + sorted(systemd_dir.glob("*.path"))
if require(bool(units), f"{rel(systemd_dir)}: nessuna unità systemd"):
    for unit in units:
        parser = configparser.ConfigParser(strict=False, interpolation=None)
        parser.optionxform = str
        try:
            parser.read_string(read(unit))
        except configparser.Error as exc:
            error(f"{rel(unit)}: unità systemd non valida: {exc}")
            continue
        require(
            parser.has_section("Unit"),
            f"{rel(unit)}: sezione [Unit] assente",
        )
        section = "Service" if unit.suffix == ".service" else "Path"
        if not require(
            parser.has_section(section),
            f"{rel(unit)}: sezione [{section}] assente",
        ):
            continue
        for key in ("ExecStart", "ExecStartPre", "ExecStartPost"):
            if not parser.has_option(section, key):
                continue
            command = parser.get(section, key).strip().lstrip("-+!@").split()[0]
            if command.startswith("/"):
                require(
                    (AIROOT / command.lstrip("/")).exists(),
                    f"{rel(unit)}: {key} usa {command}, assente dall'immagine",
                )

# ---------------------------------------------------------------------------
# 9. Traduzioni della shell e locale di sistema
# ---------------------------------------------------------------------------
# Ogni lingua deve avere lo stesso insieme di chiavi dell'italiano (la base),
# ogni chiave usata dal QML deve esistere e le locale corrispondenti devono
# essere attive in /etc/locale.gen.
I18N_DIR = PROJ / "nicoos27-shell" / "resources" / "i18n"
LANGUAGES = {
    "it": "italiano",
    "en": "inglese",
    "fr": "francese",
    "es": "spagnolo",
    "de": "tedesco",
}

catalogs: dict[str, dict] = {}
for code, name in LANGUAGES.items():
    path = I18N_DIR / f"{code}.json"
    if not require(path.is_file(), f"{rel(path)}: catalogo {name} mancante"):
        continue
    try:
        data = json.loads(read(path))
    except json.JSONDecodeError as exc:
        error(f"{rel(path)}: JSON non valido: {exc}")
        continue
    if not isinstance(data, dict):
        error(f"{rel(path)}: il catalogo deve essere un oggetto chiave/valore")
        continue
    catalogs[code] = data

if "it" in catalogs:
    base_keys = set(catalogs["it"])
    for code, data in catalogs.items():
        missing = sorted(base_keys - set(data))
        extra = sorted(set(data) - base_keys)
        if missing:
            error(f"i18n/{code}.json: chiavi mancanti rispetto all'italiano: {', '.join(missing)}")
        if extra:
            error(f"i18n/{code}.json: chiavi assenti dall'italiano: {', '.join(extra)}")

    qml_dir = PROJ / "nicoos27-shell" / "resources" / "qml"
    used_keys: set[str] = set()
    for qml in sorted(qml_dir.glob("*.qml")):
        text = read(qml)
        used_keys |= set(re.findall(r'I18n\.t\(\s*"([^"]+)"', text))
        if "I18n.t(" in text and not re.search(
            r"^import NicoOS\.I18n\s+1\.0\s*$", text, re.M
        ):
            error(f"{rel(qml)}: usa I18n senza 'import NicoOS.I18n 1.0'")
    unknown = sorted(used_keys - base_keys)
    if unknown:
        error(f"chiavi usate dal QML ma assenti dai cataloghi: {', '.join(unknown)}")

    locale_gen = AIROOT / "etc" / "locale.gen"
    if require(locale_gen.is_file(), f"{rel(locale_gen)} mancante"):
        generated = read(locale_gen)
        for locale_name in (
            "it_IT.UTF-8",
            "en_US.UTF-8",
            "fr_FR.UTF-8",
            "es_ES.UTF-8",
            "de_DE.UTF-8",
        ):
            require(
                re.search(rf"^{re.escape(locale_name)}\s+UTF-8\s*$", generated, re.M)
                is not None,
                f"{rel(locale_gen)}: locale {locale_name} non attiva",
            )

    locale_conf = AIROOT / "etc" / "locale.conf"
    if require(locale_conf.is_file(), f"{rel(locale_conf)} mancante"):
        require(
            re.search(
                r"^LANG=(it_IT|en_US|fr_FR|es_ES|de_DE)\.UTF-8\s*$", read(locale_conf), re.M
            )
            is not None,
            f"{rel(locale_conf)}: LANG deve essere una delle lingue supportate",
        )

# ---------------------------------------------------------------------------
# Esito
# ---------------------------------------------------------------------------
for message in warnings:
    print(f"AVVISO: {message}", file=sys.stderr)

if errors:
    print(f"Profilo NON coerente ({len(errors)} problemi):", file=sys.stderr)
    for message in errors:
        print(f"  - {message}", file=sys.stderr)
    sys.exit(1)

print(
    f"Profilo coerente: {len(scripts)} script, {len(entries)} voci di avvio UEFI, "
    f"{len(units)} unità systemd, {len(catalogs)} lingue, "
    "configurazioni Calamares verificate"
)
