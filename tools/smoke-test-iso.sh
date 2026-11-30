#!/usr/bin/env bash
#
# tools/smoke-test-iso.sh — test di avvio della ISO NicoOS in QEMU.
#
# Avvia la ISO senza dipendere dal menu di boot: estrae kernel e initramfs
# dall'immagine e li passa direttamente a QEMU con
#
#     console=ttyS0 nicoos.smoke=1
#
# L'unità nicoos-smoke-marker.service (attiva solo con nicoos.smoke=1) scrive
# sul console seriale "NICOOS_SMOKE: OK" quando Hyprland e nicoos-shell sono in
# esecuzione. Il test ha successo solo se vede quella riga, quindi verifica
# davvero la catena SDDM → Hyprland → shell, non solo che il kernel sia
# partito. Un panic del kernel o il marcatore di fallimento sono errori.
#
# Richiede qemu-system-x86_64 e xorriso. KVM viene usato se disponibile,
# altrimenti TCG (più lento: alza --timeout).
#
#   tools/smoke-test-iso.sh out/NicoOS-27-Extreme-x86_64.iso
#   tools/smoke-test-iso.sh --timeout 600 --keep out/NicoOS-27-Extreme-x86_64.iso
set -Eeuo pipefail

ISO=""
LABEL=""
TIMEOUT=420
MEMORY=3072
CPUS=2
KEEP=0
SAVE_LOG=""

PROJ=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)

die() { printf 'ERRORE: %s\n' "$*" >&2; exit 1; }

usage() {
    cat <<'EOF'
uso: tools/smoke-test-iso.sh [opzioni] <ISO>

  --timeout SECONDI  attesa massima del desktop (420)
  --memory MB        RAM della macchina virtuale (3072)
  --cpus N           CPU virtuali (2)
  --label ETICHETTA  etichetta del volume (default: iso_label di profiledef.sh)
  --log FILE         copia il log seriale in FILE
  --keep             conserva la cartella temporanea del test
  -h, --help         questo aiuto
EOF
}

while (( $# )); do
    case $1 in
        --timeout)
            (( $# >= 2 )) || { usage >&2; exit 2; }
            TIMEOUT=$2
            shift 2
            ;;
        --memory)
            (( $# >= 2 )) || { usage >&2; exit 2; }
            MEMORY=$2
            shift 2
            ;;
        --cpus)
            (( $# >= 2 )) || { usage >&2; exit 2; }
            CPUS=$2
            shift 2
            ;;
        --label)
            (( $# >= 2 )) || { usage >&2; exit 2; }
            LABEL=$2
            shift 2
            ;;
        --log)
            (( $# >= 2 )) || { usage >&2; exit 2; }
            SAVE_LOG=$2
            shift 2
            ;;
        --keep)
            KEEP=1
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        -*)
            printf 'opzione sconosciuta: %s\n' "$1" >&2
            usage >&2
            exit 2
            ;;
        *)
            [[ -z $ISO ]] || { usage >&2; exit 2; }
            ISO=$1
            shift
            ;;
    esac
done

[[ -n $ISO ]] || { usage >&2; exit 2; }
[[ -f $ISO ]] || die "ISO non trovata: $ISO"
[[ $TIMEOUT =~ ^[0-9]+$ ]] || die "--timeout vuole un numero di secondi"
[[ $MEMORY =~ ^[0-9]+$ ]]  || die "--memory vuole un numero di MB"
[[ $CPUS =~ ^[0-9]+$ ]]    || die "--cpus vuole un numero"

for t in qemu-system-x86_64 xorriso; do
    command -v "$t" >/dev/null 2>&1 || die "manca $t"
done

if [[ -z $LABEL ]]; then
    LABEL=$(sed -n 's/^iso_label="\([^"]*\)"$/\1/p' "$PROJ/archiso/profiledef.sh")
    [[ -n $LABEL ]] || die "iso_label non trovato in archiso/profiledef.sh (usa --label)"
fi

WORK=$(mktemp -d "${TMPDIR:-/tmp}/nicoos-smoke.XXXXXX")
LOG=$WORK/serial.log
: >"$LOG"

cleanup() {
    local status=$?
    trap - EXIT
    if [[ -n $SAVE_LOG ]]; then
        mkdir -p -- "$(dirname -- "$SAVE_LOG")"
        cp -f -- "$LOG" "$SAVE_LOG" 2>/dev/null || true
        printf 'log seriale: %s\n' "$SAVE_LOG"
    fi
    if (( KEEP )); then
        printf 'cartella del test: %s\n' "$WORK"
    else
        # xorriso estrae i file read-only: senza ripristinare la scrittura la
        # cartella temporanea non è rimovibile e il test lascia rifiuti in /tmp.
        chmod -R u+w -- "$WORK" 2>/dev/null || true
        rm -rf -- "$WORK"
    fi
    exit "$status"
}
trap cleanup EXIT

printf '==> estrazione di kernel e initramfs da %s\n' "$ISO"
xorriso -osirrox on -indev "$ISO" -extract /arch/boot/x86_64 "$WORK/boot" \
    >/dev/null 2>&1 || die "impossibile estrarre kernel/initramfs dalla ISO"
[[ -s $WORK/boot/vmlinuz-linux ]]        || die "vmlinuz-linux assente nella ISO"
[[ -s $WORK/boot/initramfs-linux.img ]]  || die "initramfs-linux.img assente nella ISO"

accel=tcg
if [[ -w /dev/kvm ]]; then
    accel=kvm
fi
printf '==> avvio in QEMU (accel=%s, %s CPU, %s MB, timeout %ss)\n' \
    "$accel" "$CPUS" "$MEMORY" "$TIMEOUT"

qemu-system-x86_64 \
    -accel "$accel" \
    -machine q35 \
    -m "$MEMORY" \
    -smp "$CPUS" \
    -kernel "$WORK/boot/vmlinuz-linux" \
    -initrd "$WORK/boot/initramfs-linux.img" \
    -append "archisobasedir=arch archisolabel=$LABEL console=ttyS0 nicoos.smoke=1 quiet loglevel=4 systemd.journald.forward_to_console=1" \
    -cdrom "$ISO" \
    -display none \
    -serial "file:$LOG" \
    -monitor none \
    -no-reboot &
QEMU_PID=$!

status=timeout
deadline=$(( SECONDS + TIMEOUT ))
while kill -0 "$QEMU_PID" 2>/dev/null; do
    if grep -q 'NICOOS_SMOKE: OK' "$LOG" 2>/dev/null; then
        status=ok
        break
    fi
    if grep -qE 'NICOOS_SMOKE: FAIL|Kernel panic' "$LOG" 2>/dev/null; then
        status=failed
        break
    fi
    if (( SECONDS >= deadline )); then
        break
    fi
    sleep 3
done

# Il marcatore può arrivare nell'ultimo istante prima della scadenza.
if [[ $status == timeout ]] && grep -q 'NICOOS_SMOKE: OK' "$LOG" 2>/dev/null; then
    status=ok
fi

kill "$QEMU_PID" 2>/dev/null || true
wait "$QEMU_PID" 2>/dev/null || true

case $status in
    ok)
        printf '==> OK: SDDM, Hyprland e nicoos-shell sono partiti nella ISO\n'
        exit 0
        ;;
    failed)
        printf '==> FALLITO: la sessione grafica non è partita\n' >&2
        ;;
    *)
        printf '==> FALLITO: nessun marcatore entro %s secondi\n' "$TIMEOUT" >&2
        ;;
esac

printf -- '---- ultime righe del log seriale ----\n' >&2
tail -n 80 "$LOG" >&2 || true
exit 1
