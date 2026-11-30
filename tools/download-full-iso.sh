#!/usr/bin/env bash
#
# Download the complete NicoOS ISO from GitHub Releases.
#
# GitHub limits each release asset to 2 GiB, so the image is published as
# four parts. This script downloads all of them, joins them into one .iso and
# checks the published SHA-256. It works on Linux and macOS.
#
#   ./DOWNLOAD-FULL-ISO.sh
#
# Optional environment variables:
#   NICOOS_REPO     GitHub repository (owner/name)
#   NICOOS_RELEASE  release tag (default: ISO1-stable)
#   NICOOS_DIR      destination directory (default: current directory)

set -Eeuo pipefail

REPO=${NICOOS_REPO:-nicoofficial804-cmd/NicoOS-27-Extreme}
TAG=${NICOOS_RELEASE:-ISO1-stable}
DIR=${NICOOS_DIR:-.}
ISO=NicoOS-27-Extreme-x86_64.iso
BASE="https://github.com/${REPO}/releases/download/${TAG}"

die() { printf 'errore: %s\n' "$*" >&2; exit 1; }
need() { command -v -- "$1" >/dev/null 2>&1 || die "comando richiesto non trovato: $1"; }

need curl
mkdir -p -- "$DIR"
cd -- "$DIR"

for n in 01 02 03 04; do
    part="${ISO}.part-${n}"
    printf '==> scarico %s\n' "$part"
    curl -fL --retry 5 --retry-delay 2 --output "$part" "${BASE}/${part}"
done

printf '==> unisco le parti in %s\n' "$ISO"
cat "${ISO}.part-01" "${ISO}.part-02" "${ISO}.part-03" "${ISO}.part-04" >"$ISO"

printf '==> scarico il checksum pubblicato\n'
curl -fsSL --retry 5 --retry-delay 2 --output "${ISO}.sha256" "${BASE}/${ISO}.sha256"
expected=$(awk 'NR == 1 { print $1 }' "${ISO}.sha256")
[[ $expected =~ ^[0-9a-fA-F]{64}$ ]] || die "checksum pubblicato non valido"

if command -v sha256sum >/dev/null 2>&1; then
    actual=$(sha256sum -- "$ISO" | awk '{ print $1 }')
elif command -v shasum >/dev/null 2>&1; then
    actual=$(shasum -a 256 -- "$ISO" | awk '{ print $1 }')
else
    die "serve sha256sum oppure shasum per verificare l'immagine"
fi

if [[ ${actual,,} != "${expected,,}" ]]; then
    die "SHA-256 non corrispondente: atteso $expected, ottenuto $actual (le parti restano nella cartella)"
fi

printf '==> checksum verificato\n'
rm -f -- "${ISO}.part-01" "${ISO}.part-02" "${ISO}.part-03" "${ISO}.part-04"
printf '\nISO completa: %s\nSHA-256: %s\n' "$(pwd)/$ISO" "$actual"
