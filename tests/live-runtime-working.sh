# Disposable verification preamble: ensure a live graphical session exists,
# then import the exact environment of Hyprland's Xwayland child.
printf 'nicoos\n' | sudo -S -p '' sh -c '
    systemctl reset-failed sddm.service 2>/dev/null || true
    systemctl restart sddm
' 2>/tmp/nicoos-session-sudo.err || { echo "SESSION-RESTART-FAILED"; cat /tmp/nicoos-session-sudo.err; }
for i in $(seq 1 75); do
    if pgrep -x Hyprland >/dev/null 2>&1 && pgrep -x nicoos-shell >/dev/null 2>&1 && pgrep -x Xwayland >/dev/null 2>&1; then break; fi
    sleep 1
done
export XDG_RUNTIME_DIR=/run/user/1000
export XDG_SESSION_TYPE=wayland
export XDG_CURRENT_DESKTOP=Hyprland
export QT_QPA_PLATFORM=wayland
export GDK_BACKEND=wayland
xpid=$(pgrep -x Xwayland | head -1)
if [ -n "${xpid:-}" ]; then
    for var in DISPLAY XAUTHORITY WAYLAND_DISPLAY; do
        val=$(tr '\0' '\n' < /proc/$xpid/environ | sed -n "s/^$var=//p" | head -1)
        [ -n "$val" ] && export "$var=$val"
    done
fi
if [ -z "${WAYLAND_DISPLAY:-}" ]; then
    for s in /run/user/1000/wayland-*; do [ -S "$s" ] && export WAYLAND_DISPLAY="${s##*/}" && break; done
fi
sig=$(ls -dt /run/user/1000/hypr/*/ 2>/dev/null | head -1)
[ -n "$sig" ] && export HYPRLAND_INSTANCE_SIGNATURE="$(basename "$sig")"
echo "SESSION-READY hypr=$(pgrep -x Hyprland | head -1) shell=$(pgrep -x nicoos-shell | head -1) xwayland=${xpid:-none} display=${DISPLAY:-none} auth=${XAUTHORITY:-none} wayland=${WAYLAND_DISPLAY:-none}"
#!/bin/sh
# Executed inside the NicoOS live session by tools/qemu-serial-run.py.
# Runs as the live user; no root operations and no persistent disk changes.
set -u

# The serial harness is not a child of the graphical session, so it does not
# inherit Hyprland's Qt/Xwayland environment. Use the same Wayland platform as
# apps launched by NicoShell, and point X11-only helpers (CopyQ) at Xwayland
# (usually :1), never at SDDM's Xorg greeter on :0.
export QT_QPA_PLATFORM="${QT_QPA_PLATFORM:-wayland}"
if [ -S /tmp/.X11-unix/X1 ]; then
    export DISPLAY=:1
elif [ -S /tmp/.X11-unix/X0 ]; then
    export DISPLAY=:0
fi
for auth in /run/user/1000/hypr/*/.Xauthority; do
    [ -f "$auth" ] && export XAUTHORITY="$auth" && break
done

PASS=0
FAIL=0
SKIP=0
APP_LOG_DIR=/tmp/nicoos-runtime
mkdir -p "$APP_LOG_DIR"

ok()  { PASS=$((PASS + 1)); printf 'PASS  %s\n' "$*"; }
bad() { FAIL=$((FAIL + 1)); printf 'FAIL  %s\n' "$*"; }
skip(){ SKIP=$((SKIP + 1)); printf 'SKIP  %s\n' "$*"; }

have() { command -v "$1" >/dev/null 2>&1; }
section() { printf '\n===== %s =====\n' "$*"; }

run_cli() {
    name=$1
    shift
    log="$APP_LOG_DIR/$name.log"
    if "$@" >"$log" 2>&1; then
        ok "$name"
    else
        bad "$name (rc=$?)"
        tail -n 12 "$log" 2>/dev/null || true
    fi
}

run_gui() {
    name=$1
    shift
    log="$APP_LOG_DIR/$name.log"
    rm -f "$log"
    if command -v setsid >/dev/null 2>&1; then
        setsid timeout 12 "$@" >"$log" 2>&1 &
    else
        timeout 12 "$@" >"$log" 2>&1 &
    fi
    pid=$!
    sleep 4
    if kill -0 "$pid" 2>/dev/null; then
        ok "$name (running after 4s)"
        kill -TERM -"$pid" 2>/dev/null || kill "$pid" 2>/dev/null || true
        sleep 1
        kill -KILL -"$pid" 2>/dev/null || true
        wait "$pid" 2>/dev/null || true
    else
        wait "$pid" 2>/dev/null
        rc=$?
        bad "$name (exited rc=$rc)"
        tail -n 15 "$log" 2>/dev/null || true
    fi
}

section "session"
printf 'uid=%s user=%s wayland=%s hypr=%s display=%s\n' \
    "$(id -u)" "$(id -un)" "${WAYLAND_DISPLAY:-none}" \
    "${HYPRLAND_INSTANCE_SIGNATURE:-none}" "${DISPLAY:-none}"
if [ -n "${WAYLAND_DISPLAY:-}" ] && [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
    ok "graphical-session environment"
else
    bad "graphical-session environment"
fi
if pgrep -x Hyprland >/dev/null 2>&1; then ok "Hyprland running"; else bad "Hyprland running"; fi
if pgrep -x nicoos-shell >/dev/null 2>&1; then ok "nicoos-shell running"; else bad "nicoos-shell running"; fi
if systemctl --user is-system-running 2>/dev/null | grep -Eq 'running|degraded'; then
    ok "user systemd manager"
else
    bad "user systemd manager"
fi

section "desktop entries and wrappers"
desktop_dir=/usr/local/share/applications
count=$(find "$desktop_dir" -maxdepth 1 -name '*.desktop' | wc -l)
[ "$count" -eq 20 ] && ok "20 NicoOS desktop entries" || bad "desktop entries: $count (expected 20)"
for f in "$desktop_dir"/*.desktop; do
    if desktop-file-validate "$f" >/dev/null 2>&1; then
        ok "desktop validate $(basename "$f")"
    else
        bad "desktop validate $(basename "$f")"
        desktop-file-validate "$f" 2>&1 | head -5
    fi
    program=$(awk -F= '/^Exec=/{v=$2; sub(/ .*/,"",v); print v; exit}' "$f")
    if [ -n "$program" ] && have "$program"; then
        ok "Exec present $(basename "$f"): $program"
    else
        bad "Exec missing $(basename "$f"): ${program:-none}"
    fi
done

section "NicoOS API"
if gdbus call --session --dest dev.nicoos.Api --object-path /dev/nicoos/Api \
    --method dev.nicoos.Api.GetVersion >"$APP_LOG_DIR/api-version.log" 2>&1; then
    grep -q '27\.0' "$APP_LOG_DIR/api-version.log" && ok "API GetVersion" || bad "API GetVersion value"
else
    bad "API GetVersion"
fi
if gdbus call --session --dest dev.nicoos.Api --object-path /dev/nicoos/Api \
    --method dev.nicoos.Api.GetAppearance >"$APP_LOG_DIR/api-appearance.log" 2>&1; then
    if grep -q 'e3272b' "$APP_LOG_DIR/api-appearance.log"; then
        ok "API GetAppearance"
    else
        bad "API GetAppearance value"
        cat "$APP_LOG_DIR/api-appearance.log" 2>/dev/null
    fi
else
    bad "API GetAppearance"
fi
if gdbus call --session --dest dev.nicoos.Api --object-path /dev/nicoos/Api \
    --method dev.nicoos.Api.ListApplications >"$APP_LOG_DIR/api-list.log" 2>&1; then
    grep -q 'Nico' "$APP_LOG_DIR/api-list.log" && ok "API ListApplications" || bad "API ListApplications value"
else
    bad "API ListApplications"
fi
if gdbus call --session --dest dev.nicoos.Api --object-path /dev/nicoos/Api \
    --method dev.nicoos.Api.RegisterApplication \
    /usr/local/share/applications/octopi.desktop >"$APP_LOG_DIR/api-register.log" 2>&1; then
    grep -q 'true' "$APP_LOG_DIR/api-register.log" && ok "API RegisterApplication" || bad "API RegisterApplication value"
else
    bad "API RegisterApplication"
fi
if gdbus call --session --dest dev.nicoos.Api --object-path /dev/nicoos/Api \
    --method dev.nicoos.Api.Notify "NicoOS test" "Runtime notification" >"$APP_LOG_DIR/api-notify.log" 2>&1; then
    ok "API Notify"
else
    bad "API Notify"
    cat "$APP_LOG_DIR/api-notify.log" 2>/dev/null
fi

section "application launch"
run_gui NicoSettings /usr/local/bin/nicoos-settings
run_gui NicoStorage /usr/local/bin/nicoos-storage
run_gui NicoNetwork /usr/local/bin/nicoos-network
run_gui NicoLogs /usr/local/bin/nicoos-logs
run_gui NicoFile /usr/local/bin/nicoos-file
run_gui NicoTerminal /usr/local/bin/nicoos-terminal
run_gui NicoBackup /usr/local/bin/nicoos-backup
run_gui NicoShare /usr/local/bin/nicoos-share
run_gui NicoClipboard /usr/local/bin/nicoos-clipboard
run_gui NicoTheme /usr/local/bin/nicoos-theme
run_gui NicoHardware /usr/local/bin/nicoos-hardware
run_gui NicoHardwareInfo /usr/local/bin/nicoos-hardware-info
run_gui NicoRollback /usr/local/bin/nicoos-rollback
run_gui BtrfsAssistant /usr/bin/btrfs-assistant
run_gui NicoPackages /usr/local/bin/nicoos-packages
run_gui NicoUpdate /usr/local/bin/nicoos-update
run_gui NicoStore /usr/local/bin/nicoos-store

section "non-interactive wrappers"
run_cli NicoRollbackStatus /usr/local/bin/nicoos-rollback --status
run_cli NicoRecoveryStatus /usr/local/bin/nicoos-recovery --status
run_cli NicoSecurityStatus /usr/local/bin/nicoos-security --status
run_cli NicoUpdateCheckStatus timeout 20 /usr/local/bin/nicoos-update-check --status
run_cli NicoThemeSync /usr/local/bin/nicoos-theme --sync
grep -q '#e3272b' "$HOME/.config/gtk-3.0/gtk.css" 2>/dev/null && ok "theme accent persisted" || bad "theme accent persisted"
if /usr/local/bin/nicoos-welcome --autostart >/dev/null 2>&1; then
    ok "NicoWelcome live autostart no-op"
else
    bad "NicoWelcome live autostart no-op"
fi
if /usr/local/bin/nicoos-welcome --check >/dev/null 2>&1; then
    ok "NicoWelcome live check is a no-op"
else
    bad "NicoWelcome live check is a no-op"
fi

section "services, network, security"
if systemctl is-active --quiet NetworkManager; then ok "NetworkManager active"; else bad "NetworkManager active"; fi
if nmcli -t -f STATE general 2>/dev/null | grep -q '^connected'; then ok "NetworkManager connected"; else bad "NetworkManager connected"; fi
if ip -4 route 2>/dev/null | grep -q '^default'; then ok "IPv4 default route"; else bad "IPv4 default route"; fi
if systemctl is-active --quiet firewalld; then ok "firewalld active"; else bad "firewalld active"; fi
if firewall-cmd --state >"$APP_LOG_DIR/firewall-state.log" 2>&1; then
    ok "firewall-cmd state"
else
    bad "firewall-cmd state"
    cat "$APP_LOG_DIR/firewall-state.log" 2>/dev/null
fi
if systemctl is-active --quiet cockpit.socket; then ok "cockpit.socket active"; else bad "cockpit.socket active"; fi
if ss -ltn 2>/dev/null | grep -q '127.0.0.1:9090'; then ok "Cockpit loopback listener"; else bad "Cockpit loopback listener"; fi
if curl -kfsS -o /dev/null --max-time 8 https://127.0.0.1:9090/; then ok "Cockpit local HTTPS"; else bad "Cockpit local HTTPS"; fi
if have firewall-config; then ok "firewall-config GUI present"; else bad "firewall-config GUI present"; fi

section "Octopi / pacman / Flatpak"
if have octopi; then ok "octopi binary"; else bad "octopi binary"; fi
if pacman -Dk >/dev/null 2>&1; then ok "pacman database check"; else bad "pacman database check"; fi
if ! have checkupdates; then
    bad "checkupdates binary"
elif [ -z "$(find /var/lib/pacman/sync -maxdepth 1 -name '*.db' -print -quit 2>/dev/null)" ]; then
    skip "checkupdates (live ISO has no synced pacman databases)"
else
    if checkupdates >"$APP_LOG_DIR/checkupdates.log" 2>&1; then
        ok "checkupdates available"
    else
        rc=$?
        if [ "$rc" -eq 2 ]; then
            ok "checkupdates available (no updates)"
        else
            bad "checkupdates available (rc=$rc)"
            tail -n 8 "$APP_LOG_DIR/checkupdates.log" 2>/dev/null
        fi
    fi
fi
if flatpak --version >/dev/null 2>&1; then ok "flatpak binary"; else bad "flatpak binary"; fi
if flatpak remotes --user 2>/dev/null | grep -q '^flathub'; then
    ok "Flathub user remote"
else
    bad "Flathub user remote"
fi
if flatpak remotes --user 2>/dev/null | grep -q '^flathub'; then
    if timeout 25 flatpak remote-info --user flathub org.gnome.Calculator >"$APP_LOG_DIR/flatpak-info.log" 2>&1; then
        ok "Flatpak remote metadata"
    else
        bad "Flatpak remote metadata"
        tail -n 10 "$APP_LOG_DIR/flatpak-info.log"
    fi
else
    skip "Flatpak remote metadata (no remote)"
fi

section "clipboard and theme"
if have copyq; then
    copyq --version >"$APP_LOG_DIR/copyq-version.log" 2>&1 && ok "CopyQ version" || bad "CopyQ version"
    if DISPLAY="${DISPLAY:-:1}" QT_QPA_PLATFORM=xcb copyq add "nicoos clipboard test" >/dev/null 2>&1 \
        && DISPLAY="${DISPLAY:-:1}" QT_QPA_PLATFORM=xcb copyq read 0 2>/dev/null | grep -q 'nicoos clipboard test'; then
        ok "CopyQ add/read"
    else
        bad "CopyQ add/read"
    fi
else
    bad "CopyQ binary"
fi
if have nwg-look; then ok "nwg-look binary"; else bad "nwg-look binary"; fi

section "summary"
printf 'RESULT PASS=%s FAIL=%s SKIP=%s\n' "$PASS" "$FAIL" "$SKIP"
[ "$FAIL" -eq 0 ]
