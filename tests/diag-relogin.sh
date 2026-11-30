#!/bin/sh
set -u
echo "RELOGIN-BEGIN"
wait_hypr() {
    i=0
    while [ "$i" -lt 45 ]; do
        pgrep -x Hyprland >/dev/null 2>&1 && return 0
        sleep 1
        i=$((i + 1))
    done
    return 1
}
show_state() {
    echo "--- state: $1"
    ps -eo pid,ppid,user,stat,comm,args --sort=pid | grep -E 'Hyprland|start-hypr|nicoos|sddm|Xorg|Xwayland' | grep -v grep || true
    tail -n 25 /run/user/1000/nicoos/session.log 2>/dev/null || true
}
show_state initial
printf 'nicoos\n' | sudo -S -p '' sh -c '
    sed -i "s/^Relogin=true$/Relogin=false/" /etc/sddm.conf.d/20-nicoos-live-autologin.conf
    systemctl restart sddm
' 2>&1
show_state after-restart-relogin-false
if wait_hypr; then echo "HYPR-AFTER-FALSE=yes"; else echo "HYPR-AFTER-FALSE=no"; fi
show_state final-false
printf 'nicoos\n' | sudo -S -p '' sh -c '
    sed -i "s/^Relogin=false$/Relogin=true/" /etc/sddm.conf.d/20-nicoos-live-autologin.conf
    systemctl restart sddm
' 2>&1
show_state after-restart-relogin-true
if wait_hypr; then echo "HYPR-AFTER-TRUE=yes"; else echo "HYPR-AFTER-TRUE=no"; fi
show_state final-true
echo "RELOGIN-END"
