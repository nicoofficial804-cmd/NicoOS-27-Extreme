#!/usr/bin/env bash
#
# build.sh — compila la ISO NicoOS 27 Extreme da questo repository.
#
#   ./build.sh              compila tutto ciò che manca, poi la ISO
#   ./build.sh --clean      ricompila da zero tutti i pacchetti e la ISO
#   ./build.sh --branding   rigenera solo gli asset grafici
#   ./build.sh --check      esegue solo i controlli preliminari
#
# La compilazione è divisa in passi tutti riproducibili:
#   build/steps/01-toolchain.sh   prepara il chroot di compilazione (una volta)
#   build/steps/02-calamares.sh   compila Calamares 3.4.2 (AUR) nel chroot
#   build/steps/03-shell.sh       compila nicoos27-shell (README_SHELL.md)
#   build/steps/04-packages.sh    impacchetta entrambi nel repository [nicoos]
#   tools/make-branding.py         sfondo / logo / splash
#   mkarchiso                      assembla la ISO
#
# Il tutto gira senza privilegi: ogni passo che richiede root gira dentro
# `unshare --map-auto --map-root-user` con i wrapper pacstrap e arch-chroot
# compatibili con la sandbox in build/bin. Nessun disco fisico viene mai
# toccato.
#
# Garanzie sulla pubblicazione:
#   * un lock esclusivo impedisce due build contemporanee;
#   * controlli preliminari (strumenti, namespace utente, spazio libero,
#     coerenza del profilo) prima di qualsiasi lavoro;
#   * mkarchiso scrive in .build/iso-out; l'immagine viene verificata e solo
#     poi pubblicata in out/ con un mv atomico, quindi una build fallita non
#     tocca l'ultima ISO buona;
#   * con NICOOS_SMOKE_TEST=1 la ISO viene avviata in QEMU e la sessione
#     grafica deve partire prima della pubblicazione;
#   * con NICOOS_GPG_KEY impostata ISO, checksum e manifest vengono firmati e
#     la firma viene verificata subito;
#   * accanto alla ISO vengono scritti il checksum e il manifest della build.
set -Eeuo pipefail
umask 0022

PROJ=$(cd -- "$(dirname -- "$0")" && pwd -P)
B=$PROJ/.build
PROFILE=$PROJ/archiso
OUT=$PROJ/out
ISO_STAGE=$B/iso-out
LOCK=$B/build.lock

export PATH="$PROJ/build/bin:$B/tools/usr/bin:$PATH"
export NICOOS_CHROOT_BINDS="$PROJ"
export LC_ALL=C

log()  { printf '\n\033[1;36m==>\033[0m \033[1m%s\033[0m\n' "$*"; }
info() { printf '    %s\n' "$*"; }
warn() { printf '\033[1;33mAVVISO:\033[0m %s\n' "$*" >&2; }
fail() { printf '\033[1;31mERRORE:\033[0m %s\n' "$*" >&2; exit 1; }
have() { command -v -- "$1" >/dev/null 2>&1; }

usage() {
    cat <<'EOF'
uso: ./build.sh [--clean] [--branding] [--check]

  (nessuna opzione)  compila ciò che manca, poi la ISO
  --clean            ricompila da zero pacchetti e ISO
  --branding         rigenera solo gli asset grafici
  --check            esegue solo i controlli preliminari (host, spazio, profilo)
  -h, --help         questo aiuto

Variabili d'ambiente:
  NICOOS_MIN_FREE_GB   spazio libero minimo richiesto prima di compilare (6)
  NICOOS_MIN_ISO_MB    dimensione minima accettata per la ISO prodotta (500)
  NICOOS_SMOKE_TEST    1 per avviare la ISO in QEMU prima di pubblicarla
  NICOOS_SMOKE_TIMEOUT attesa massima del desktop nel test di avvio (420 s)
  NICOOS_GPG_KEY       chiave GPG con cui firmare ISO, checksum e manifest
  NICOOS_GPG_PASSPHRASE passphrase della chiave (facoltativa)
EOF
}

CLEAN=0
BRANDING_ONLY=0
CHECK_ONLY=0
for arg in "$@"; do
    case $arg in
        --clean)     CLEAN=1 ;;
        --branding)  BRANDING_ONLY=1 ;;
        --check)     CHECK_ONLY=1 ;;
        -h|--help)   usage; exit 0 ;;
        *)           fail "opzione sconosciuta: $arg (vedi ./build.sh --help)" ;;
    esac
done

# ---------------------------------------------------------------------------
# 0. Un solo processo di build alla volta
# ---------------------------------------------------------------------------
# Due build contemporanee scriverebbero sulle stesse cartelle di lavoro
# (.build/work, .build/packages, il profilo) e si distruggerebbero a vicenda.
mkdir -p -- "$B" "$OUT"
exec 9>"$LOCK"
flock -n 9 || fail "un'altra build è già in corso (lock: $LOCK)"

# ---------------------------------------------------------------------------
# Controlli preliminari
# ---------------------------------------------------------------------------
check_space() {
    local avail_kb need_kb need_gb
    need_gb=${NICOOS_MIN_FREE_GB:-6}
    need_kb=$(( need_gb * 1024 * 1024 ))
    avail_kb=$(df -Pk -- "$PROJ" | awk 'NR==2 {print $4}')
    [[ $avail_kb =~ ^[0-9]+$ ]] || fail "impossibile determinare lo spazio libero di $PROJ"
    if (( avail_kb < need_kb )); then
        fail "spazio libero insufficiente in $PROJ: $((avail_kb / 1024 / 1024)) GB, servono almeno ${need_gb} GB.
Libera spazio oppure imposta NICOOS_MIN_FREE_GB a un valore più basso."
    fi
    info "spazio libero: $((avail_kb / 1024 / 1024)) GB (minimo ${need_gb} GB)"
}

preflight() {
    local missing=() t
    for t in python3 unshare flock sha256sum df stat xorriso; do
        have "$t" || missing+=("$t")
    done
    (( ${#missing[@]} == 0 )) || fail "strumenti mancanti sull'host: ${missing[*]}"

    [[ -f $PROFILE/profiledef.sh ]]    || fail "profilo archiso incompleto: $PROFILE/profiledef.sh"
    [[ -f $PROFILE/packages.x86_64 ]]  || fail "elenco pacchetti mancante: $PROFILE/packages.x86_64"
    [[ -f $PROFILE/pacman.conf.in ]]   || fail "template pacman mancante: $PROFILE/pacman.conf.in"

    unshare --map-auto --map-root-user true >/dev/null 2>&1 || \
        fail "i namespace utente non privilegiati non sono disponibili.
Servono a girare come root solo dentro la sandbox. Verifica:
  unshare --map-auto --map-root-user id"

    [[ -w $B ]]   || fail "cartella di build non scrivibile: $B"
    [[ -w $OUT ]] || fail "cartella di output non scrivibile: $OUT"

    check_space

    log "verifica di coerenza del profilo (tools/check-profile.py)"
    python3 "$PROJ/tools/check-profile.py"

    log "verifica del livello di integrazione applicativa (tools/check-integration.py)"
    python3 "$PROJ/tools/check-integration.py"
}

generate_branding() {
    log "generazione dell'identità visiva di NicoOS"
    python3 "$PROJ/tools/make-branding.py"
}

# ---------------------------------------------------------------------------
# Pulizia in uscita
# ---------------------------------------------------------------------------
# La staging della ISO e il file temporaneo di pubblicazione non devono
# sopravvivere a una build fallita; l'ultima ISO pubblicata invece resta.
PUBLISH_TMP=""
cleanup() {
    local status=$?
    trap - EXIT
    if [[ -n $PUBLISH_TMP ]]; then
        rm -f -- "$PUBLISH_TMP" 2>/dev/null || true
    fi
    if [[ -d $ISO_STAGE ]]; then
        rm -rf -- "$ISO_STAGE" 2>/dev/null || true
    fi
    exit "$status"
}
trap cleanup EXIT

if (( BRANDING_ONLY )); then
    generate_branding
    exit 0
fi

preflight
if (( CHECK_ONLY )); then
    log "controlli preliminari superati (nessuna compilazione eseguita)"
    exit 0
fi

generate_branding

# ---------------------------------------------------------------------------
# 1. Ambiente di compilazione e pacchetti
# ---------------------------------------------------------------------------
if (( CLEAN )); then
    log "pulizia degli artefatti di compilazione precedenti"
    rm -rf -- "$B/root" "$B/stage" "$B/packages" "$B/work" "$B/src/build-shell"
fi

log "verifica della toolchain di compilazione"
"$PROJ/build/steps/01-toolchain.sh"

[[ -x $B/stage/calamares/usr/bin/calamares ]] || {
    log "compilazione di Calamares 3.4.2 (AUR)"
    "$PROJ/build/steps/02-calamares.sh"
}

# Lo stage della shell viene riusato tra una build e l'altra. Se un file dei
# sorgenti è più recente del binario già impacchettato va ricompilato: senza
# questo controllo le modifiche (per esempio a packaging/nicoos-shell.lua, che
# l'ISO installa in /usr/share/nicoos-shell) non arriverebbero mai.
shell_stage=$B/stage/nicoos-shell/usr/bin/nicoos-shell
if [[ ! -x $shell_stage ]] || \
   [[ -n $(find "$PROJ/nicoos27-shell" -newer "$shell_stage" -print -quit 2>/dev/null) ]]; then
    log "compilazione della shell NicoOS (nicoos27-shell)"
    "$PROJ/build/steps/03-shell.sh"
fi

log "impacchettamento di calamares e nicoos-shell nel repository [nicoos]"
"$PROJ/build/steps/04-packages.sh"

# Le applicazioni che non sono nei repository Arch (Octopi, Qt-Sudo,
# LocalSend) vengono compilate dai sorgenti/deb upstream e aggiunte allo
# stesso repository [nicoos].
log "compilazione delle applicazioni integrate (Octopi, Qt-Sudo, LocalSend)"
"$PROJ/build/steps/05-apps.sh"

# Il livello NicoOS (voci .desktop, icone, wrapper, API D-Bus, default
# GTK/KDE/WezTerm) è un pacchetto separato e tracciato da pacman.
log "creazione del livello di integrazione nicoos-integration"
"$PROJ/build/steps/06-integration.sh"

# ---------------------------------------------------------------------------
# 2. Preparazione del profilo archiso
# ---------------------------------------------------------------------------
# La sostituzione è fatta in bash e non con sed: un percorso che contiene &, |
# o \ non deve poter rompere il file generato.
log "preparazione del profilo archiso"
template=$(<"$PROFILE/pacman.conf.in")
[[ $template == *@NICOOS_REPO@* ]] || \
    fail "$PROFILE/pacman.conf.in non contiene il segnaposto @NICOOS_REPO@"
printf '%s\n' "${template//@NICOOS_REPO@/$B/packages}" >"$PROFILE/pacman.conf"
grep -Fqx "Server = file://$B/packages" "$PROFILE/pacman.conf" || \
    fail "pacman.conf generato senza il repository locale [nicoos]"

# Tutto ciò che sta in ./wallpapers viene copiato in /usr/share/nicoos/wallpapers
# nel profilo: è una delle cartelle cercate da WallpaperManager, quindi il
# selettore di sfondi della shell li vede sia nella ISO live sia nel sistema
# installato (Calamares scompatta lo stesso root file system).
log "impacchettamento degli sfondi di ./wallpapers"
WP_SRC=$PROJ/wallpapers
WP_DST=$PROFILE/airootfs/usr/share/nicoos/wallpapers
rm -rf -- "$WP_DST"
mkdir -p -- "$WP_DST"
shopt -s nullglob nocaseglob
wallpapers=("$WP_SRC"/*.png "$WP_SRC"/*.jpg "$WP_SRC"/*.webp "$WP_SRC"/*.bmp)
shopt -u nullglob nocaseglob
if (( ${#wallpapers[@]} )); then
    cp -f -- "${wallpapers[@]}" "$WP_DST/"
else
    warn "nessuno sfondo in $WP_SRC: il selettore di sfondi resterà senza immagini"
fi
info "${#wallpapers[@]} sfondi inclusi in /usr/share/nicoos/wallpapers"

# La shell viene installata nel chroot della ISO da customize_airootfs.sh a
# partire da un pacchetto: è questo che la rende un pacchetto tracciato sul
# sistema installato.
shopt -s nullglob
shell_pkgs=("$B"/packages/nicoos-shell-*.pkg.tar.zst)
shopt -u nullglob
(( ${#shell_pkgs[@]} == 1 )) || \
    fail "atteso un solo pacchetto nicoos-shell in $B/packages, trovati ${#shell_pkgs[@]}"
mkdir -p -- "$PROFILE/airootfs/root"
rm -f -- "$PROFILE"/airootfs/root/nicoos-shell-*.pkg.tar.zst
cp -f -- "${shell_pkgs[0]}" "$PROFILE/airootfs/root/"

# ---------------------------------------------------------------------------
# 3. Compilazione della ISO (in staging)
# ---------------------------------------------------------------------------
# mkarchiso scrive solo in .build/iso-out: finché l'immagine non è verificata,
# out/ continua a contenere l'ultima ISO buona.
log "compilazione della ISO con mkarchiso (staging: $ISO_STAGE)"
rm -rf -- "$ISO_STAGE"
mkdir -p -- "$ISO_STAGE"

# Un'esecuzione precedente dentro il namespace di compilazione lascia file di
# proprietà di root; un semplice rm non li può rimuovere, quindi riprova con la
# stessa mappatura degli uid.
if [ -e "$B/work" ]; then
    rm -rf -- "$B/work" 2>/dev/null || \
        unshare --map-auto --map-root-user rm -rf -- "$B/work"
fi

unshare --map-auto --map-root-user --mount --pid --fork --mount-proc \
    env PATH="$PROJ/build/bin:$B/tools/usr/bin:$PATH" NICOOS_CHROOT_BINDS="$PROJ" \
    mkarchiso -v -w "$B/work" -o "$ISO_STAGE" "$PROFILE"

# ---------------------------------------------------------------------------
# 4. Verifica e pubblicazione atomica
# ---------------------------------------------------------------------------
verify_iso() {
    local iso=$1 size min_bytes listing min_mb
    min_mb=${NICOOS_MIN_ISO_MB:-500}
    min_bytes=$(( min_mb * 1024 * 1024 ))
    size=$(stat -c %s -- "$iso") || fail "impossibile leggere la dimensione di $iso"
    (( size >= min_bytes )) || \
        fail "ISO sospetta: $((size / 1024 / 1024)) MB, attesi almeno ${min_mb} MB"
    listing=$(xorriso -indev "$iso" -find /arch -type f 2>/dev/null) || \
        fail "xorriso non riesce a leggere $iso: immagine ISO non valida"
    # xorriso elenca ogni percorso tra apici singoli: basta cercare il nome.
    grep -q '/airootfs\.sfs' <<<"$listing" || fail "l'ISO non contiene airootfs.sfs"
    grep -q '/vmlinuz-linux' <<<"$listing" || fail "l'ISO non contiene il kernel vmlinuz-linux"
    info "ISO verificata: $((size / 1024 / 1024)) MB, kernel e airootfs.sfs presenti"
}

write_manifest() {
    local final=$1 sha=$2
    local manifest=$final.manifest tmp=$final.manifest.new
    local commit worktree shell_ver cal_ver archiso_ver
    if git -C "$PROJ" rev-parse --git-dir >/dev/null 2>&1; then
        commit=$(git -C "$PROJ" rev-parse --short=12 HEAD 2>/dev/null || printf 'sconosciuto')
        if [[ -n $(git -C "$PROJ" status --porcelain 2>/dev/null) ]]; then
            worktree="modificato"
        else
            worktree="pulito"
        fi
    else
        commit="sconosciuto"
        worktree="sconosciuto"
    fi
    shell_ver=$(sed -n 's/^project(nicoos27-shell VERSION \([0-9.]*\).*/\1/p' \
        "$PROJ/nicoos27-shell/CMakeLists.txt" 2>/dev/null)
    shell_ver=${shell_ver:-sconosciuta}
    cal_ver=$(find "$B/packages" -maxdepth 1 -name 'calamares-*.pkg.tar.zst' -printf '%f\n' \
        2>/dev/null | sed 's/^calamares-//; s/-x86_64\.pkg\.tar\.zst$//' | sort -V | tail -n1)
    cal_ver=${cal_ver:-sconosciuta}
    archiso_ver=$(find "$B/cache/pacman" -maxdepth 1 -name 'archiso-*.pkg.tar.zst' -printf '%f\n' \
        2>/dev/null | sed 's/^archiso-//; s/-any\.pkg\.tar\.zst$//; s/-x86_64\.pkg\.tar\.zst$//' \
        | sort -V | tail -n1)
    archiso_ver=${archiso_ver:-sconosciuta}

    {
        printf '# NicoOS 27 Extreme — manifest della build pubblicata\n'
        printf 'distribution=NicoOS 27 Extreme\n'
        printf 'version=27\n'
        printf 'iso=%s\n' "$(basename -- "$final")"
        printf 'sha256=%s\n' "$sha"
        printf 'size_bytes=%s\n' "$(stat -c %s -- "$final")"
        printf 'built_at=%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
        printf 'git_commit=%s\n' "$commit"
        printf 'git_worktree=%s\n' "$worktree"
        printf 'nicoos_shell=%s\n' "$shell_ver"
        printf 'calamares=%s\n' "$cal_ver"
        printf 'archiso=%s\n' "$archiso_ver"
        printf 'host_arch=%s\n' "$(uname -m)"
        printf 'signed=%s\n' "${SIGNED:-no}"
        printf 'gpg_key=%s\n' "${SIGN_KEY_FPR:-}"
    } >"$tmp"
    mv -f -- "$tmp" "$manifest"
    printf '%s\n' "$manifest"
}

shopt -s nullglob
staged=("$ISO_STAGE"/*.iso)
shopt -u nullglob
(( ${#staged[@]} == 1 )) || \
    fail "mkarchiso ha prodotto ${#staged[@]} ISO in $ISO_STAGE (attesa una sola)"
built=${staged[0]}

verify_iso "$built"

# ---------------------------------------------------------------------------
# 4b. Test di avvio in QEMU (facoltativo)
# ---------------------------------------------------------------------------
# Il test avvia davvero l'immagine e pretende che SDDM arrivi a Hyprland e a
# nicoos-shell: una ISO che si monta ma non mostra il desktop non viene
# pubblicata. Gira prima del mv in out/, quindi una regressione non tocca
# l'ultima ISO buona.
if [[ ${NICOOS_SMOKE_TEST:-0} == 1 ]]; then
    log "test di avvio della ISO in QEMU (tools/smoke-test-iso.sh)"
    "$PROJ/tools/smoke-test-iso.sh" --timeout "${NICOOS_SMOKE_TIMEOUT:-420}" \
        --log "$B/last-smoke.log" "$built"
    info "la ISO ha avviato SDDM, Hyprland e nicoos-shell"
fi

iso_name=$(sed -n 's/^iso_name="\([^"]*\)"$/\1/p' "$PROFILE/profiledef.sh")
iso_name=${iso_name:-NicoOS-27-Extreme}
final=$OUT/${iso_name}-x86_64.iso

# mv nella stessa cartella di destinazione: l'ultima ISO buona viene sostituita
# solo quando la nuova è completa e verificata.
PUBLISH_TMP=$OUT/.$(basename -- "$final").new
rm -f -- "$PUBLISH_TMP"
mv -f -- "$built" "$PUBLISH_TMP"
mv -f -- "$PUBLISH_TMP" "$final"
PUBLISH_TMP=""

sha_file=$final.sha256
( cd -- "$OUT" && sha256sum -- "$(basename -- "$final")" >"$(basename -- "$sha_file").new" )
mv -f -- "$sha_file.new" "$sha_file"
( cd -- "$OUT" && sha256sum -c --quiet "$(basename -- "$sha_file")" ) || \
    fail "il checksum appena scritto non corrisponde a $final"
sha=$(cut -d' ' -f1 "$sha_file")

# ---------------------------------------------------------------------------
# 5. Firma degli artefatti (facoltativa)
# ---------------------------------------------------------------------------
# Senza chiave la release esce comunque, ma il manifest lo dichiara
# (signed=no): chi scarica sa che può contare solo sul checksum.
SIGNED=no
SIGN_KEY_FPR=""
if [[ -n ${NICOOS_GPG_KEY:-} ]]; then
    log "firma della release con GPG (${NICOOS_GPG_KEY})"
    "$PROJ/tools/sign-release.sh" --key "$NICOOS_GPG_KEY" "$final" "$sha_file"
    SIGNED=yes
    SIGN_KEY_FPR=$(gpg --batch --with-colons --list-secret-keys -- "$NICOOS_GPG_KEY" \
        | awk -F: '/^fpr:/ { print $10; exit }')
    info "chiave di firma: ${SIGN_KEY_FPR:-$NICOOS_GPG_KEY}"
fi

manifest=$(write_manifest "$final" "$sha")

# Anche il manifest è firmato, così l'elenco degli artefatti non può essere
# riscritto senza che la firma non verifichi.
if [[ $SIGNED == yes ]]; then
    log "firma del manifest"
    "$PROJ/tools/sign-release.sh" --key "$NICOOS_GPG_KEY" "$manifest"
fi

artifacts=("$final" "$sha_file" "$manifest")
if [[ $SIGNED == yes ]]; then
    artifacts+=("$final.sig" "$sha_file.sig" "$manifest.sig")
fi

log "completato"
ls -lh -- "${artifacts[@]}"
printf '\nISO:      %s\nSHA256:   %s\nMANIFEST: %s\n' "$final" "$sha_file" "$manifest"
if [[ $SIGNED == yes ]]; then
    printf 'FIRMA:    %s (chiave %s)\n' "$final.sig" "$SIGN_KEY_FPR"
fi
