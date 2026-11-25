#!/usr/bin/env bash
#
# tools/sign-release.sh — firma con GPG gli artefatti pubblicati di NicoOS.
#
# Produce una firma ASCII detached accanto a ogni file (`<file>.sig`) e la
# verifica subito: una release che non si può verificare non deve uscire.
#
#   tools/sign-release.sh --key <fingerprint> out/NicoOS-27-Extreme-x86_64.iso \
#       out/NicoOS-27-Extreme-x86_64.iso.sha256 out/NicoOS-27-Extreme-x86_64.iso.manifest
#
# La chiave si può passare con --key oppure con NICOOS_GPG_KEY. Se la chiave
# ha una passphrase, mettila in NICOOS_GPG_PASSPHRASE (usata via stdin, non
# sulla riga di comando).
#
# Uscita: 0 se tutti i file sono firmati e la firma verifica, 2 su uso errato,
# 1 su qualunque altro errore.
set -Eeuo pipefail

KEY=${NICOOS_GPG_KEY:-}
FILES=()

die() { printf 'ERRORE: %s\n' "$*" >&2; exit 1; }

usage() {
    cat <<'EOF'
uso: tools/sign-release.sh [--key <fingerprint>] FILE [FILE...]

Firma con GPG (firma detached ASCII, <file>.sig) e verifica ogni FILE.
La chiave viene da --key oppure da NICOOS_GPG_KEY.
La passphrase, se serve, viene da NICOOS_GPG_PASSPHRASE.
EOF
}

while (( $# )); do
    case $1 in
        --key)
            (( $# >= 2 )) || { usage >&2; exit 2; }
            KEY=$2
            shift 2
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        --)
            shift
            FILES+=("$@")
            break
            ;;
        -*)
            printf 'opzione sconosciuta: %s\n' "$1" >&2
            usage >&2
            exit 2
            ;;
        *)
            FILES+=("$1")
            shift
            ;;
    esac
done

(( ${#FILES[@]} > 0 )) || { usage >&2; exit 2; }
[[ -n $KEY ]] || die "nessuna chiave: usa --key oppure imposta NICOOS_GPG_KEY"
command -v gpg >/dev/null 2>&1 || die "gpg non è installato"

gpg --batch --list-secret-keys -- "$KEY" >/dev/null 2>&1 \
    || die "la chiave segreta GPG '$KEY' non è nel keyring"

# La passphrase non deve mai comparire in ps: passa da stdin.
sign_args=(--batch --yes --armor --detach-sign --local-user "$KEY")
if [[ -n ${NICOOS_GPG_PASSPHRASE:-} ]]; then
    sign_args+=(--pinentry-mode loopback --passphrase-fd 0)
fi

for f in "${FILES[@]}"; do
    [[ -f $f ]] || die "file assente: $f"
    [[ -s $f ]] || die "file vuoto: $f"

    sig=$f.sig
    rm -f -- "$sig"
    if [[ -n ${NICOOS_GPG_PASSPHRASE:-} ]]; then
        printf '%s' "$NICOOS_GPG_PASSPHRASE" \
            | gpg "${sign_args[@]}" --output "$sig" "$f" \
            || die "firma di $f fallita"
    else
        gpg "${sign_args[@]}" --output "$sig" "$f" \
            || die "firma di $f fallita"
    fi

    [[ -s $sig ]] || die "firma non prodotta per $f"
    gpg --batch --verify "$sig" "$f" >/dev/null 2>&1 \
        || die "la firma di $f non verifica"

    printf '    firmato: %s (%s)\n' "$f" "$sig"
done

fpr=$(gpg --batch --with-colons --list-secret-keys -- "$KEY" \
    | awk -F: '/^fpr:/ { print $10; exit }')
printf 'chiave di firma: %s\n' "${fpr:-$KEY}"
