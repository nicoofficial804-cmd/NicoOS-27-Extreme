#!/bin/sh
set -u
echo "FINALDIAG-BEGIN"
echo "=== date ==="; date -Is
echo "=== ps ==="
ps -eo pid,ppid,user,stat,comm,args --sort=pid | grep -E 'Hyprland|start-hypr|nicoos|sddm|Xorg|Xwayland' | grep -v grep || true
echo "=== session log ==="
cat /run/user/1000/nicoos/session.log 2>&1 || true
echo "=== hyprland logs ==="
for d in /run/user/1000/hypr/*; do
    [ -f "$d/hyprland.log" ] || continue
    echo "--- $d ---"
    tail -n 70 "$d/hyprland.log" 2>&1 || true
done
echo "=== last failure ==="
cat /home/nicoos/.cache/nicoos/last-failure 2>&1 || true
echo "=== sddm journal ==="
printf 'nicoos\n' | sudo -S -p '' journalctl -b -u sddm --no-pager -n 120 2>&1 || true
echo "=== session files ==="
find /run/user/1000 -maxdepth 3 \( -name '*.log' -o -name '.socket.sock' -o -name 'wayland-*' \) -printf '%TY-%Tm-%Td %TH:%TM:%TS %p\n' 2>/dev/null | sort | tail -40
echo "=== shell/coredump ==="
printf 'nicoos\n' | sudo -S -p '' coredumpctl list --no-pager 2>&1 | tail -15 || true
echo "FINALDIAG-END"
