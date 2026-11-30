#!/bin/sh
set -u
echo "DIAG boot=$(cat /proc/sys/kernel/random/boot_id)"
echo "DIAG user=$(id -un) uid=$(id -u) groups=$(id -Gn)"
echo "DIAG wayland=${WAYLAND_DISPLAY:-none} hypr=${HYPRLAND_INSTANCE_SIGNATURE:-none}"
echo "DIAG processes:"
ps -eo pid,user,comm,args --sort=pid | grep -E 'Hyprland|nicoos-shell|sddm|wayland|Xwayland|dbus-daemon' | grep -v grep | head -30
echo "DIAG sessions:"
loginctl list-sessions --no-legend 2>&1 | head -10
echo "DIAG sddm unit:"
systemctl status sddm --no-pager 2>&1 | head -20
echo "DIAG failed system units:"
systemctl --failed --no-pager --no-legend 2>&1 | head -20
echo "DIAG failed user units:"
systemctl --user --failed --no-pager --no-legend 2>&1 | head -20
echo "DIAG runtime files:"
ls -la /run/user/1000/ 2>&1 | head -30
ls -la /run/user/1000/hypr/*/.socket.sock /run/user/1000/wayland-* 2>&1 | head -20
echo "DIAG sddm journal:"
journalctl -b -u sddm --no-pager 2>&1 | tail -60
echo "DIAG user journal:"
journalctl --user -b --no-pager 2>&1 | tail -120
echo "DIAG hyprctl:"
hyprctl version 2>&1 | head -5
