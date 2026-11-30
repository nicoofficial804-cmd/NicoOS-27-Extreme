#!/usr/bin/env bash
#
# build/steps/06-integration.sh — crea il pacchetto nicoos-integration.
#
# Il pacchetto contiene SOLO il livello NicoOS: voci .desktop brandizzate,
# icone generate, wrapper /usr/local/bin/nicoos-*, servizio D-Bus, timer
# aggiornamenti, default GTK/KDE/WezTerm e documentazione. Le applicazioni
# upstream restano pacchetti separati.
set -euo pipefail

# shellcheck source=../lib/common.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../lib" && pwd)/common.sh"

INTEGRATION_VERSION=27.0.0
INTEGRATION_PKGREL=1
STAGE=$B/stage/nicoos-integration
PKGDIR=$B/packages
SOURCE=$PROJ/integration

[[ -d $SOURCE ]] || die "albero di integrazione assente: $SOURCE"
[[ -x $PROJ/tools/make-integration-assets.py ]] || \
    die "generatore icone assente: tools/make-integration-assets.py"

log "preparazione dello stage nicoos-integration"
rm -rf -- "$STAGE"
mkdir -p -- "$STAGE"
cp -a -- "$SOURCE/." "$STAGE/"

python3 "$PROJ/tools/make-integration-assets.py" \
    --dest "$STAGE/usr/share/icons/hicolor/scalable/apps"

chmod 0755 "$STAGE"/usr/local/bin/nicoos-*
chmod 0755 "$STAGE/usr/lib/nicoos/nicoos-api"
chmod 0644 "$STAGE"/usr/share/dbus-1/services/*.service

# Il timer è abilitato per tutti gli utenti; il symlink è nel pacchetto così
# vale anche per gli account creati dopo l'installazione.
mkdir -p "$STAGE/etc/systemd/user/default.target.wants"
ln -sfn /usr/lib/systemd/user/nicoos-update-check.timer \
    "$STAGE/etc/systemd/user/default.target.wants/nicoos-update-check.timer"

if command -v desktop-file-validate >/dev/null 2>&1; then
    log "validazione delle voci .desktop"
    while IFS= read -r desktop; do
        if ! desktop-file-validate "$desktop" 2>"$desktop.err"; then
            grep -v 'warning:' "$desktop.err" >&2 || true
            if grep -q 'error:' "$desktop.err"; then
                rm -f "$desktop.err"
                die "desktop entry non valida: $desktop"
            fi
        fi
        rm -f "$desktop.err"
    done < <(find "$STAGE/usr/local/share/applications" -name '*.desktop' -type f)
fi

python3 -m py_compile "$STAGE/usr/lib/nicoos/nicoos-api"
rm -rf "$STAGE/usr/lib/nicoos/__pycache__"
install -d -m0755 "$STAGE/var/lib/nicoos"
{
    printf 'package=nicoos-integration\n'
    printf 'version=%s-%s\n' "$INTEGRATION_VERSION" "$INTEGRATION_PKGREL"
    printf 'components=NicoSettings,NicoUpdate,NicoRollback,NicoStorage,NicoNetwork,NicoLogs,NicoRecovery,NicoStore,NicoFile,NicoTerminal,NicoBackup,NicoWelcome,NicoShare,NicoClipboard,NicoTheme,NicoSecurity,NicoHardware,NicoOS API\n'
    printf 'pacman_gui=octopi\n'
    printf 'flatpak_store=discover\n'
} >"$STAGE/var/lib/nicoos/integration-info"

mapfile -t app_depends <<'DEPS'
gnome-control-center
octopi
pacman-contrib
timeshift
btrfs-assistant
baobab
network-manager-applet
nm-connection-editor
ksystemlog
discover
qqc2-desktop-style
flatpak
dolphin
wezterm
pika-backup
localsend
copyq
nwg-look
cockpit
firewalld
firewall-config
hardinfo2
mission-center
zenity
python-gobject
firefox
nftables
xdg-desktop-portal-gtk
DEPS

args=(--name nicoos-integration --version "$INTEGRATION_VERSION"
    --release "$INTEGRATION_PKGREL" --arch any
    --desc "NicoOS 27 Extreme application integration layer (branding, wrappers, API, desktop defaults)"
    --url "https://nicoofficial804-cmd.github.io/NicoOS-27-Extreme/" --license MIT
    --stage "$STAGE" --out "$PKGDIR")
for dep in "${app_depends[@]}"; do
    args+=(--depends "$dep")
done
args+=(--optdepends "gnome-keyring: segreti delle applicazioni GTK")
args+=(--optdepends "systemrescue: immagine di recupero scaricabile da NicoRecovery")

log "creazione del pacchetto nicoos-integration $INTEGRATION_VERSION-$INTEGRATION_PKGREL"
pkg=$("$PROJ/build/bin/mkpkg" "${args[@]}" | tail -n1)
[[ -f $pkg ]] || die "pacchetto nicoos-integration non creato"

# Contenuto minimo: se una di queste voci manca, il desktop non è integrato.
for path in \
    usr/local/bin/nicoos-settings \
    usr/local/bin/nicoos-update \
    usr/local/bin/nicoos-recovery \
    usr/local/share/applications/org.gnome.Settings.desktop \
    usr/local/share/applications/octopi.desktop \
    usr/local/share/applications/nicoos-security.desktop \
    usr/lib/nicoos/nicoos-api \
    usr/share/dbus-1/services/dev.nicoos.Api.service \
    usr/lib/systemd/user/nicoos-update-check.timer; do
    bsdtar -tf "$pkg" | grep -qx "$path" || die "contenuto mancante in $pkg: $path"
done

log "aggiunta di nicoos-integration al repository [nicoos]"
repo-add --quiet --remove "$PKGDIR/nicoos.db.tar.gz" "$pkg" \
    || die "repo-add è fallito per nicoos-integration"

info "nicoos-integration: $(basename -- "$pkg")"
