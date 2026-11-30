#!/usr/bin/env bash
#
# build/steps/05-apps.sh — compila le applicazioni che non sono nei repo Arch.
#
# Produce in .build/packages, e aggiunge al repository locale [nicoos]:
#   qt-sudo-2.4.1-1-x86_64.pkg.tar.zst    (dipendenza di Octopi)
#   octopi-0.19.0-3-x86_64.pkg.tar.zst    (GUI pacman primaria di NicoOS)
#   localsend-1.19.0-2-x86_64.pkg.tar.zst (NicoShare, dal .deb upstream)
#
# I valori sono fissati e verificati: una versione AUR diversa interrompe la
# build invece di produrre un pacchetto con metadati non corrispondenti.
set -euo pipefail

# shellcheck source=../lib/common.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../lib" && pwd)/common.sh"

PKGDIR=$B/packages
STAGE_QTS=$B/stage/qt-sudo
STAGE_OCTOPI=$B/stage/octopi
STAGE_LOCALSEND=$B/stage/localsend
SRC=$B/src

OCTOPI_VERSION=0.19.0
OCTOPI_PKGREL=3
OCTOPI_SHA256=bf2f6e2ab6208a020fd34fa6d88eaad5268132c4e38369818fd74267c0c54525
OCTOPI_URL="https://github.com/aarnt/octopi/archive/refs/tags/v${OCTOPI_VERSION}.tar.gz"
ALPM_OCTOPI_COMMIT=0ed2a8bd6b869f40683cf7a79727dc64d7da274e

QTSUDO_VERSION=2.4.1
QTSUDO_PKGREL=1
QTSUDO_SHA256=00c880d41e2a29641516294386b07a485f4650b178f4ca12d17cf4dc18eff824
QTSUDO_URL="https://github.com/aarnt/qt-sudo/archive/refs/tags/v${QTSUDO_VERSION}.tar.gz"

LOCALSEND_VERSION=1.19.0
LOCALSEND_PKGREL=2
LOCALSEND_SHA256=f2cc2d1f8a2542799576e4c1cc61ed1f35c6a7dba2f375870e8500eab6fbfe66
LOCALSEND_URL="https://github.com/localsend/localsend/releases/download/v${LOCALSEND_VERSION}/LocalSend-${LOCALSEND_VERSION}-linux-x86-64.deb"

mkdir -p -- "$PKGDIR" "$SRC"

[[ -x $B/root/usr/bin/cmake ]] || die "toolchain assente: esegui prima build/steps/01-toolchain.sh"
for pkg in qtermwidget qt6-multimedia qt6-5compat qt6-tools vala git; do
    pkg_in_root "$B/root" "$pkg" || \
        die "dipendenza di compilazione assente dal chroot: $pkg (rilancia build/steps/01-toolchain.sh)"
done

fetch() {
    local url=$1 dest=$2 sum=$3
    if [[ ! -f $dest ]]; then
        log "download di $(basename -- "$dest")"
        curl -fL --retry 3 --connect-timeout 20 -o "$dest.part" "$url" \
            || die "download fallito: $url"
        mv -- "$dest.part" "$dest"
    fi
    printf '%s  %s\n' "$sum" "$dest" | sha256sum -c - >/dev/null \
        || die "sha256 non corrispondente per $(basename -- "$dest")"
}

# ---------------------------------------------------------------------------
# 1. qt-sudo (Octopi lo usa per le operazioni che richiedono root)
# ---------------------------------------------------------------------------
build_qtsudo() {
    local tarball=$B/cache/src/qt-sudo-${QTSUDO_VERSION}.tar.gz
    local src=$SRC/qt-sudo
    local pkg=$PKGDIR/qt-sudo-${QTSUDO_VERSION}-${QTSUDO_PKGREL}-x86_64.pkg.tar.zst

    if [[ -f $pkg ]]; then
        log "qt-sudo ${QTSUDO_VERSION}-${QTSUDO_PKGREL} già compilato"
        return 0
    fi

    fetch "$QTSUDO_URL" "$tarball" "$QTSUDO_SHA256"
    rm -rf -- "$src"
    mkdir -p -- "$src"
    bsdtar -xf "$tarball" -C "$src" --strip-components 1

    log "compilazione di qt-sudo $QTSUDO_VERSION"
    rm -rf -- "$STAGE_QTS"
    mkdir -p -- "$STAGE_QTS"
    chroot_run "$B/root" /bin/bash -c '
        set -euo pipefail
        cd "$1"
        qmake6 PREFIX="$2/usr"
        make -j"$(nproc)"
        make install
        install -Dm644 LICENSE "$2/usr/share/licenses/qt-sudo/LICENSE"
    ' nicoos-qtsudo "$src" "$STAGE_QTS"

    [[ -x $STAGE_QTS/usr/bin/qt-sudo ]] || die "qt-sudo non ha installato /usr/bin/qt-sudo"
    "$PROJ/build/bin/mkpkg" --name qt-sudo --version "$QTSUDO_VERSION" \
        --release "$QTSUDO_PKGREL" --arch x86_64 \
        --desc "Qt sudo helper used by Octopi" \
        --url "https://github.com/aarnt/qt-sudo" --license "LGPL2.1" \
        --stage "$STAGE_QTS" --out "$PKGDIR" \
        --depends gcc-libs --depends glibc --depends qt6-base --depends sudo >/dev/null
    info "qt-sudo: $(basename -- "$pkg")"
}

# ---------------------------------------------------------------------------
# 2. Octopi (GUI pacman primaria)
# ---------------------------------------------------------------------------
build_octopi() {
    local tarball=$B/cache/src/octopi-${OCTOPI_VERSION}.tar.gz
    local src=$SRC/octopi
    local pkg=$PKGDIR/octopi-${OCTOPI_VERSION}-${OCTOPI_PKGREL}-x86_64.pkg.tar.zst

    if [[ -f $pkg ]]; then
        log "octopi ${OCTOPI_VERSION}-${OCTOPI_PKGREL} già compilato"
        return 0
    fi

    fetch "$OCTOPI_URL" "$tarball" "$OCTOPI_SHA256"
    rm -rf -- "$src"
    mkdir -p -- "$src"
    bsdtar -xf "$tarball" -C "$src" --strip-components 0

    local upstream=$src/octopi-${OCTOPI_VERSION}
    [[ -d $upstream ]] || die "sorgente Octopi non trovato in $upstream"

    if [[ ! -d $src/alpm_octopi_utils/.git ]]; then
        log "clone di alpm_octopi_utils @ ${ALPM_OCTOPI_COMMIT:0:12}"
        rm -rf -- "$src/alpm_octopi_utils"
        git clone --quiet https://github.com/aarnt/alpm_octopi_utils.git \
            "$src/alpm_octopi_utils" || die "clone di alpm_octopi_utils fallito"
    fi
    git -C "$src/alpm_octopi_utils" checkout --quiet "$ALPM_OCTOPI_COMMIT" \
        || die "commit alpm_octopi_utils $ALPM_OCTOPI_COMMIT non disponibile"

    log "compilazione di Octopi $OCTOPI_VERSION"
    rm -rf -- "$STAGE_OCTOPI"
    mkdir -p -- "$STAGE_OCTOPI"
    chroot_run "$B/root" /bin/bash -c '
        set -euo pipefail
        src=$1
        stage=$2
        cd "$src"
        rm -rf build_alpm build_octopi fakeinstall
        cmake -B build_alpm -S alpm_octopi_utils -G Ninja \
            -DCMAKE_BUILD_TYPE=None -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_SKIP_RPATH=ON
        cmake --build build_alpm --parallel "$(nproc)"
        DESTDIR="$src/fakeinstall" cmake --install build_alpm
        cmake -B build_octopi -S octopi-0.19.0 -G Ninja \
            -DCMAKE_BUILD_TYPE=None -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_SKIP_RPATH=ON \
            -Dalpm_octopi_utils_DIR="$src/fakeinstall/usr/lib/cmake/alpm_octopi_utils/" \
            -DUSE_KF6NOTIFICATIONS=OFF
        cmake --build build_octopi --parallel "$(nproc)"
        DESTDIR="$stage" cmake --install build_octopi
        install -Dm644 "$src/fakeinstall/usr/lib/libalpm_octopi_utils.so" \
            "$stage/usr/lib/libalpm_octopi_utils.so"
        mkdir -p "$stage/usr/share/icons/hicolor/scalable/apps"
        if [ -f "$stage/usr/share/icons/hicolor/48x48/apps/octopi.svg" ]; then
            mv "$stage/usr/share/icons/hicolor/48x48/apps/octopi.svg" \
               "$stage/usr/share/icons/hicolor/scalable/apps/octopi.svg"
        fi
        if [ ! -f "$stage/usr/share/applications/octopi.desktop" ]; then
            install -Dm644 "$src/octopi-0.19.0/octopi.desktop" \
                "$stage/usr/share/applications/octopi.desktop"
        fi
    ' nicoos-octopi "$src" "$STAGE_OCTOPI"

    [[ -x $STAGE_OCTOPI/usr/bin/octopi ]] || die "Octopi non ha installato /usr/bin/octopi"
    [[ -f $STAGE_OCTOPI/usr/share/applications/octopi.desktop ]] \
        || die "Octopi non ha installato octopi.desktop"

    "$PROJ/build/bin/mkpkg" --name octopi --version "$OCTOPI_VERSION" \
        --release "$OCTOPI_PKGREL" --arch x86_64 \
        --desc "A powerful Pacman frontend using Qt libs" \
        --url "https://github.com/aarnt/octopi" --license "GPL-2.0-or-later" \
        --stage "$STAGE_OCTOPI" --out "$PKGDIR" \
        --depends qt6-base --depends qt6-multimedia --depends qt6-svg \
        --depends qtermwidget --depends pacman --depends pacman-contrib \
        --depends qt-sudo --depends hicolor-icon-theme >/dev/null
    info "octopi: $(basename -- "$pkg")"
}

# ---------------------------------------------------------------------------
# 3. LocalSend (dal pacchetto .deb ufficiale, come il PKGBUILD AUR)
# ---------------------------------------------------------------------------
build_localsend() {
    local deb=$B/cache/src/LocalSend-${LOCALSEND_VERSION}-linux-x86-64.deb
    local work=$SRC/localsend
    local pkg=$PKGDIR/localsend-${LOCALSEND_VERSION}-${LOCALSEND_PKGREL}-x86_64.pkg.tar.zst

    if [[ -f $pkg ]]; then
        log "localsend ${LOCALSEND_VERSION}-${LOCALSEND_PKGREL} già compilato"
        return 0
    fi

    fetch "$LOCALSEND_URL" "$deb" "$LOCALSEND_SHA256"
    rm -rf -- "$work" "$STAGE_LOCALSEND"
    mkdir -p -- "$work" "$STAGE_LOCALSEND"
    bsdtar -xf "$deb" -C "$work" data.tar.zst || die "data.tar.zst non estratto dal .deb"
    bsdtar -xf "$work/data.tar.zst" -C "$STAGE_LOCALSEND" || die "payload LocalSend non estratto"

    local desktop=$STAGE_LOCALSEND/usr/share/applications/org.localsend.localsend_app.desktop
    [[ -f $desktop ]] || die "desktop entry LocalSend assente nel .deb"
    mv -- "$desktop" "$STAGE_LOCALSEND/usr/share/applications/localsend.desktop"
    sed -i 's/^Exec=localsend_app/Exec=localsend/' \
        "$STAGE_LOCALSEND/usr/share/applications/localsend.desktop"
    sed -i 's/^Icon=.*/Icon=localsend/' \
        "$STAGE_LOCALSEND/usr/share/applications/localsend.desktop"

    local res
    for res in 128x128 256x256; do
        if [[ -f $STAGE_LOCALSEND/usr/share/icons/hicolor/$res/apps/localsend_app.png ]]; then
            mv "$STAGE_LOCALSEND/usr/share/icons/hicolor/$res/apps/localsend_app.png" \
               "$STAGE_LOCALSEND/usr/share/icons/hicolor/$res/apps/localsend.png"
        fi
    done

    [[ -d $STAGE_LOCALSEND/opt/localsend_app ]] || die "payload /opt/localsend_app assente"
    mv "$STAGE_LOCALSEND/opt/localsend_app" "$STAGE_LOCALSEND/opt/localsend"
    if [[ -f $STAGE_LOCALSEND/opt/localsend/localsend_app ]]; then
        mv "$STAGE_LOCALSEND/opt/localsend/localsend_app" \
           "$STAGE_LOCALSEND/opt/localsend/localsend"
    fi
    install -d -m0755 "$STAGE_LOCALSEND/usr/bin"
    ln -sfn /opt/localsend/localsend "$STAGE_LOCALSEND/usr/bin/localsend"

    # Il target è assoluto (/opt/localsend/localsend): dentro lo stage il
    # controllo -x seguirebbe il link sul sistema host e fallirebbe.
    [[ -L $STAGE_LOCALSEND/usr/bin/localsend ]] || die "symlink /usr/bin/localsend non creato"
    [[ -f $STAGE_LOCALSEND/usr/share/applications/localsend.desktop ]] \
        || die "desktop entry localsend.desktop assente"

    "$PROJ/build/bin/mkpkg" --name localsend --version "$LOCALSEND_VERSION" \
        --release "$LOCALSEND_PKGREL" --arch x86_64 \
        --desc "An open source cross-platform alternative to AirDrop" \
        --url "https://localsend.org/" --license "Apache-2.0" \
        --stage "$STAGE_LOCALSEND" --out "$PKGDIR" \
        --provides localsend-bin \
        --depends fuse2 --depends xdg-user-dirs \
        --depends libayatana-appindicator --depends libayatana-indicator >/dev/null
    info "localsend: $(basename -- "$pkg")"
}

build_qtsudo
build_octopi
build_localsend

# ---------------------------------------------------------------------------
# 4. Repository [nicoos]
# ---------------------------------------------------------------------------
log "aggiunta delle applicazioni al repository [nicoos]"
repo-add --quiet --remove "$PKGDIR/nicoos.db.tar.gz" \
    "$PKGDIR/qt-sudo-${QTSUDO_VERSION}-${QTSUDO_PKGREL}-x86_64.pkg.tar.zst" \
    "$PKGDIR/octopi-${OCTOPI_VERSION}-${OCTOPI_PKGREL}-x86_64.pkg.tar.zst" \
    "$PKGDIR/localsend-${LOCALSEND_VERSION}-${LOCALSEND_PKGREL}-x86_64.pkg.tar.zst" \
    || die "repo-add è fallito per le applicazioni integrate"

info "pacchetti applicativi pronti in $PKGDIR"
