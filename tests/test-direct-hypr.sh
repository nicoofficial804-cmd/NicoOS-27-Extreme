#!/bin/sh
set -u
echo "DIRECT-BEGIN"
if printf 'nicoos\n' | sudo -S -p '' systemctl stop sddm 2>/tmp/nicoos-sudo.err; then
    echo "sddm stopped"
else
    echo "sddm stop failed"
    cat /tmp/nicoos-sudo.err 2>/dev/null
fi
sleep 2
unset LIBGL_ALWAYS_SOFTWARE
export XDG_RUNTIME_DIR=/run/user/1000
export XDG_SESSION_TYPE=wayland
export XDG_CURRENT_DESKTOP=Hyprland
export QT_QPA_PLATFORM=wayland
export QT_QUICK_BACKEND=software
export XCURSOR_THEME=Adwaita
export XCURSOR_SIZE=24
timeout 18 Hyprland >/tmp/hypr-direct.log 2>&1
rc=$?
echo "direct_rc=$rc"
tail -100 /tmp/hypr-direct.log 2>&1
echo "DIRECT-END"
