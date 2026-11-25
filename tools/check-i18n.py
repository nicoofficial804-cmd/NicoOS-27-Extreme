#!/usr/bin/env python3
"""tools/check-i18n.py — verifica le traduzioni di NicoOS.

Controlla che:

* i cataloghi della shell abbiano le stesse chiavi in it/en/fr/es/de, senza
  valori vuoti e con gli stessi segnaposto (%1, {nome});
* ogni chiave usata dal QML e dal C++ esista nei cataloghi;
* nessuna stringa visibile all'utente resti scritta a mano nel QML della shell
  o nelle notifiche C++;
* il greeter SDDM e le slide di Calamares abbiano tutte e cinque le lingue,
  con le stesse chiavi, e che ogni t("...") usato esista;
* la traduzione italiana di Calamares (build/i18n/calamares_it_IT.ts) sia
  completa, senza segnaposto mancanti e con le forme plurali piene.

Non compila nulla e non modifica file. Uscita 0 se è tutto coerente, 1 con
l'elenco dei problemi altrimenti. Gira in CI e prima di una release.
"""

from __future__ import annotations

import json
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

PROJ = Path(__file__).resolve().parent.parent
I18N = PROJ / "nicoos27-shell" / "resources" / "i18n"
QML_DIR = PROJ / "nicoos27-shell" / "resources" / "qml"
SRC = PROJ / "nicoos27-shell" / "src"
SDDM = PROJ / "archiso" / "airootfs" / "usr" / "share" / "sddm" / "themes" / "nicoos" / "Main.qml"
SLIDES = PROJ / "archiso" / "airootfs" / "etc" / "calamares" / "branding" / "nicoos" / "show.qml"
CAL_TS = PROJ / "build" / "i18n" / "calamares_it_IT.ts"

LANGUAGES = ("it", "en", "fr", "es", "de")

errors: list[str] = []


def rel(path: Path) -> str:
    try:
        return str(path.relative_to(PROJ))
    except ValueError:
        return str(path)


def error(message: str) -> None:
    errors.append(message)


# ---------------------------------------------------------------------------
# 1. Cataloghi della shell
# ---------------------------------------------------------------------------
catalogs: dict[str, dict] = {}
for code in LANGUAGES:
    path = I18N / f"{code}.json"
    if not path.is_file():
        error(f"catalogo mancante: {rel(path)}")
        continue
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except json.JSONDecodeError as exc:
        error(f"{rel(path)}: JSON non valido: {exc}")
        continue
    if not isinstance(data, dict):
        error(f"{rel(path)}: deve essere un oggetto chiave/valore")
        continue
    catalogs[code] = data


def slots(text: str) -> list[str]:
    return sorted(re.findall(r"%[0-9]", text)) + sorted(
        re.findall(r"\{[^}]+\}", text)
    )


if "it" in catalogs:
    base = catalogs["it"]
    for code, data in catalogs.items():
        for missing in sorted(set(base) - set(data)):
            error(f"i18n/{code}.json: manca la chiave '{missing}'")
        for extra in sorted(set(data) - set(base)):
            error(f"i18n/{code}.json: chiave non presente in it.json: '{extra}'")
        for key, value in data.items():
            if not isinstance(value, str) or not value.strip():
                error(f"i18n/{code}.json: '{key}' è vuota")
                continue
            if key in base and isinstance(base[key], str) and slots(base[key]) != slots(value):
                error(
                    f"i18n/{code}.json: segnaposto diversi da it.json per '{key}' "
                    f"({slots(base[key])} vs {slots(value)})"
                )

# ---------------------------------------------------------------------------
# 2. Chiavi usate dal codice
# ---------------------------------------------------------------------------
used: set[str] = set()
for path in sorted(QML_DIR.glob("*.qml")):
    used |= set(re.findall(r'I18n\.t\(\s*"([^"]+)"', path.read_text(encoding="utf-8")))
for path in sorted(SRC.rglob("*.cpp")):
    used |= set(re.findall(r'I18n::text\(\s*"([^"]+)"', path.read_text(encoding="utf-8")))

if "it" in catalogs:
    for key in sorted(used - set(catalogs["it"])):
        error(f"chiave usata nel codice ma assente dai cataloghi: '{key}'")

# ---------------------------------------------------------------------------
# 3. QML della shell: nessun testo fisso
# ---------------------------------------------------------------------------
ALLOWED_QML = {"NicoOS"}
FORMAT_ONLY = re.compile(r"^[HhmsdMy:.,\-/ ]+$")

for path in sorted(QML_DIR.glob("*.qml")):
    text = path.read_text(encoding="utf-8")
    for match in re.finditer(
        r'\b(text|placeholderText|title|toolTipText)\s*:\s*"((?:[^"\\]|\\.)*)"', text
    ):
        prop, value = match.group(1), match.group(2)
        if value in ALLOWED_QML or value.startswith("\\u") or FORMAT_ONLY.match(value):
            continue
        error(f"{rel(path)} ({prop}): testo non tradotto: {value!r}")

# ---------------------------------------------------------------------------
# 4. C++: notifiche senza testi fissi
# ---------------------------------------------------------------------------
NOTIFY_LITERAL = re.compile(r"\b(?:notifyUser|notify)\(\s*\"")
ITALIAN_WORDS = (
    "Immagine",
    "Password errata",
    "Nessun blocco",
    "Blocco schermo non",
    "Registrazione non",
    "Registrazione salvata",
    "Nessun video",
    "Sfondo non",
    "Uscita non",
    "Hyprland non si",
    "Installa swaybg",
    "Installa wf-recorder",
    "Luce notturna non",
    "Caffeina non",
    "Profili energetici non",
    "Screenshot non",
    "Screenshot salvato",
)

for path in sorted(SRC.rglob("*.cpp")):
    for lineno, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        if line.strip().startswith(("//", "*", "/*")):
            continue
        if NOTIFY_LITERAL.search(line):
            error(f"{rel(path)}:{lineno}: notifica con testo fisso (usa I18n::text)")
        for word in ITALIAN_WORDS:
            if word in line:
                error(f"{rel(path)}:{lineno}: testo italiano fisso: '{word}'")

# ---------------------------------------------------------------------------
# 5. Tabelle di traduzione QML (greeter SDDM e slide di Calamares)
# ---------------------------------------------------------------------------
def qml_tables(path: Path) -> tuple[str, dict[str, set[str]]]:
    if not path.is_file():
        error(f"file mancante: {rel(path)}")
        return "", {}
    text = path.read_text(encoding="utf-8")
    block = re.search(r"translations:\s*\(\{(.*?)\n\s{4}\}\)", text, re.S)
    if block is None:
        error(f"{rel(path)}: tabella 'translations' non trovata")
        return text, {}
    tables: dict[str, set[str]] = {}
    for lang in re.finditer(
        r"^\s{8}(it|en|fr|es|de):\s*\{\s*$(.*?)^\s{8}\},?\s*$",
        block.group(1),
        re.S | re.M,
    ):
        tables[lang.group(1)] = set(re.findall(r"(\w+)\s*:\s*\"", lang.group(2)))
    return text, tables


for path, label in ((SDDM, "greeter"), (SLIDES, "slide Calamares")):
    text, tables = qml_tables(path)
    if not tables:
        continue
    if set(tables) != set(LANGUAGES):
        error(
            f"{rel(path)}: {label} tradotto in {sorted(tables)}, "
            f"attese {sorted(LANGUAGES)}"
        )
        continue
    keys = set().union(*tables.values())
    for code, values in tables.items():
        for missing in sorted(keys - values):
            error(f"{rel(path)}: la lingua '{code}' non ha la chiave '{missing}'")
        for extra in sorted(values - keys):
            error(f"{rel(path)}: la lingua '{code}' ha una chiave in più: '{extra}'")
    for key in sorted(set(re.findall(r"\bt\(\s*\"(\w+)\"", text)) - keys):
        error(f"{rel(path)}: t(\"{key}\") non esiste nelle traduzioni")

# ---------------------------------------------------------------------------
# 6. Greeter: nessun testo fisso oltre al marchio
# ---------------------------------------------------------------------------
if SDDM.is_file():
    text = SDDM.read_text(encoding="utf-8")
    for match in re.finditer(r'\btext\s*:\s*"((?:[^"\\]|\\.)*)"', text):
        value = match.group(1)
        if value in ALLOWED_QML or value.startswith("\\u"):
            continue
        error(f"{rel(SDDM)}: testo fisso: {value!r}")

# ---------------------------------------------------------------------------
# 7. Traduzione italiana di Calamares (file .ts completo)
# ---------------------------------------------------------------------------
cal_messages = 0
if not CAL_TS.is_file():
    error(f"traduzione italiana di Calamares mancante: {rel(CAL_TS)}")
else:
    try:
        root = ET.parse(CAL_TS).getroot()
    except ET.ParseError as exc:
        error(f"{rel(CAL_TS)}: XML non valido: {exc}")
        root = None
    if root is not None:
        for message in root.iter("message"):
            cal_messages += 1
            source = message.findtext("source") or ""
            tr = message.find("translation")
            if tr is None or tr.get("type") == "unfinished":
                error(f"{rel(CAL_TS)}: stringa non tradotta: {source[:60]!r}")
                continue
            forms = [form.text or "" for form in tr.findall("numerusform")]
            value = "".join(forms) if forms else (tr.text or "")
            if not value.strip():
                error(f"{rel(CAL_TS)}: traduzione vuota: {source[:60]!r}")
                continue
            if message.get("numerus") == "yes" and (
                len(forms) != 3 or any(not form.strip() for form in forms)
            ):
                error(f"{rel(CAL_TS)}: forme plurali incomplete: {source[:60]!r}")
            if set(re.findall(r"%\d", source)) != set(re.findall(r"%\d", value)):
                error(f"{rel(CAL_TS)}: segnaposto diversi da source: {source[:60]!r}")

# ---------------------------------------------------------------------------
# Esito
# ---------------------------------------------------------------------------
if errors:
    print(f"Traduzioni NON coerenti ({len(errors)} problemi):", file=sys.stderr)
    for message in errors:
        print(f"  - {message}", file=sys.stderr)
    sys.exit(1)

print(
    f"Traduzioni coerenti: {len(catalogs)} lingue, "
    f"{len(catalogs.get('it', {}))} chiavi, {len(used)} chiavi usate dal codice, "
    f"greeter e slide in 5 lingue, Calamares it_IT {cal_messages} messaggi"
)
