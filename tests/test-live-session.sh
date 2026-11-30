#!/bin/sh
set -u
echo "SESSIONTEST-BEGIN"
printf 'nicoos\n' | sudo -S -p '' sh -c '
    sed -i "s/^    HYPRLAND_CMD=start-hyprland$/    HYPRLAND_CMD=Hyprland/" /usr/local/bin/nicoos-session
    grep -n "HYPRLAND_CMD=" /usr/local/bin/nicoos-session
    systemctl restart sddm
' 2>/tmp/nicoos-session-sudo.err
rc=$?
echo "session_mod_rc=$rc"
cat /tmp/nicoos-session-sudo.err 2>/dev/null
sleep 15
echo "SESSIONTEST-PS"
ps -eo pid,ppid,user,stat,comm,args --sort=pid | grep -E 'Hyprland|start-hypr|nicoos|sddm|Xwayland' | grep -v grep
echo "SESSIONTEST-HYPRCTL"
hyprctl version 2>&1 | head -8
echo "SESSIONTEST-LOG"
cat /run/user/1000/nicoos/session.log 2>&1 | tail -60
echo "SESSIONTEST-FAILURE"
cat "$HOME/.cache/nicoos/last-failure" 2>&1
echo "SESSIONTEST-END"
