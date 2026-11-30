#!/bin/sh
set -u
echo "PS-BEGIN"
ps -eo pid,ppid,user,stat,comm,args --sort=pid | grep -E 'Hyprland|start-hypr|nicoos|sddm|Xwayland' | grep -v grep
echo "PS-END"
echo "DRI-BEGIN"
ls -l /dev/dri 2>&1
cat /proc/modules 2>/dev/null | grep -i -E 'virtio|drm|bochs' | head -20
dmesg 2>/dev/null | grep -i -E 'virtio|drm|render|bochs|amdgpu' | tail -40
echo "DRI-END"
echo "HYPRDIR-BEGIN"
find /run/user/1000/hypr -maxdepth 2 -ls 2>&1 | head -40
for f in /run/user/1000/hypr/*/hyprland.log; do
    echo "=== $f ==="
    tail -120 "$f" 2>&1
done
echo "HYPRDIR-END"
echo "USERFAIL-BEGIN"
systemctl --user --failed --no-pager 2>&1
echo "USERFAIL-END"
echo "HYPRSESSION-BEGIN"
journalctl --user -b --no-pager 2>&1 | grep -i -E 'hypr|session|start-hypr|dumped|core|killed' | tail -80
echo "HYPRSESSION-END"
echo "SYSTEMSESSION-BEGIN"
journalctl -b --no-pager 2>&1 | grep -i -E 'sddm|session|hypr|killed|segfault|core' | tail -80
echo "SYSTEMSESSION-END"
