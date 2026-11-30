#!/bin/sh
set -u
echo "FAILDIAG-BEGIN"
printf 'nicoos\n' | sudo -S -p '' sh -c '
    systemctl reset-failed sddm.service 2>/dev/null || true
    systemctl restart sddm
' 2>&1 || true
for i in $(seq 1 60); do
    pgrep -x Hyprland >/dev/null 2>&1 && pgrep -x Xwayland >/dev/null 2>&1 && break
    sleep 1
done
export XDG_RUNTIME_DIR=/run/user/1000
export XDG_SESSION_TYPE=wayland
export XDG_CURRENT_DESKTOP=Hyprland
export QT_QPA_PLATFORM=wayland
xpid=$(pgrep -x Xwayland | head -1)
if [ -n "${xpid:-}" ]; then
    for var in DISPLAY XAUTHORITY WAYLAND_DISPLAY XDG_SESSION_ID; do
        val=$(tr '\0' '\n' < /proc/$xpid/environ | sed -n "s/^$var=//p" | head -1)
        [ -n "$val" ] && export "$var=$val"
    done
fi
sig=$(ls -dt /run/user/1000/hypr/*/ 2>/dev/null | head -1)
[ -n "$sig" ] && export HYPRLAND_INSTANCE_SIGNATURE="$(basename "$sig")"
echo "env: display=${DISPLAY:-none} auth=${XAUTHORITY:-none} session=${XDG_SESSION_ID:-none} wayland=${WAYLAND_DISPLAY:-none}"
echo "loginctl:"; loginctl list-sessions --no-legend 2>&1
echo "x11 sockets:"; ls -la /tmp/.X11-unix 2>&1
echo "hypr auth:"; find /run/user/1000/hypr -maxdepth 2 -name '.Xauthority' -ls 2>&1
echo "polkit units:"; systemctl --user list-unit-files 'hyprpolkit*' 2>&1; systemctl --user status hyprpolkitagent.service --no-pager -n 20 2>&1 || true
echo "polkit process:"; pgrep -af 'polkit|hyprpolkit' || true
echo "discover version:"; plasma-discover --version 2>&1; echo "rc=$?"
echo "nicoos-store run:"; timeout 10 /usr/local/bin/nicoos-store 2>&1; echo "rc=$?"
echo "plasma-discover run:"; timeout 10 plasma-discover 2>&1; echo "rc=$?"
echo "plasma-discover wayland+xcb:"; QT_QPA_PLATFORM='wayland;xcb' timeout 10 plasma-discover 2>&1; echo "rc=$?"
echo "firewall:"; firewall-cmd --state 2>&1; echo "rc=$?"
echo "copyq version:"; QT_QPA_PLATFORM=xcb copyq --version 2>&1; echo "rc=$?"
echo "copyq add:"; QT_QPA_PLATFORM=xcb copyq add 'diag clipboard' 2>&1; echo "rc=$?"
echo "copyq read:"; QT_QPA_PLATFORM=xcb copyq read 0 2>&1; echo "rc=$?"
echo "notify:"; gdbus call --session --dest org.freedesktop.Notifications --object-path /org/freedesktop/Notifications --method org.freedesktop.Notifications.GetServerInformation 2>&1; echo "rc=$?"
echo "FAILDIAG-END"
