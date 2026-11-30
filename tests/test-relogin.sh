#!/bin/sh
set -u
echo "RELOGIN-TEST-BEGIN"
old=$(pgrep -x Hyprland | head -1)
sid=$(loginctl list-sessions --no-legend 2>/dev/null | awk '$3=="seat0" {print $1; exit}')
echo "old_hypr=${old:-none} old_session=${sid:-none}"
if [ -z "${old:-}" ] || [ -z "${sid:-}" ]; then
    echo "RELOGIN-TEST-RESULT=FAIL no graphical session before relogin"
    cat /run/user/1000/nicoos/session.log 2>/dev/null || true
    echo "RELOGIN-TEST-END"
    exit 1
fi
printf 'nicoos\n' | sudo -S -p '' loginctl terminate-session "$sid" 2>&1 || true
new=""
i=0
while [ "$i" -lt 75 ]; do
    candidate=$(pgrep -x Hyprland | head -1)
    if [ -n "$candidate" ] && [ "$candidate" != "$old" ] && pgrep -x nicoos-shell >/dev/null 2>&1; then
        new=$candidate
        break
    fi
    sleep 1
    i=$((i + 1))
done
echo "new_hypr=${new:-none}"
if [ -n "$new" ]; then
    echo "RELOGIN-TEST-RESULT=PASS"
else
    echo "RELOGIN-TEST-RESULT=FAIL"
fi
ps -eo pid,ppid,user,stat,comm,args --sort=pid | grep -E 'Hyprland|nicoos|sddm|Xwayland' | grep -v grep || true
tail -n 25 /run/user/1000/nicoos/session.log 2>/dev/null || true
echo "RELOGIN-TEST-END"
