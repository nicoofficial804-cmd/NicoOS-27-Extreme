#!/bin/sh
set -u
echo "SESSIONLOG-BEGIN"
cat /run/user/1000/nicoos/session.log 2>&1
echo "SESSIONLOG-END"
echo "FAILURE-BEGIN"
cat "$HOME/.cache/nicoos/last-failure" 2>&1
echo "FAILURE-END"
echo "EMERGENCYLOG-BEGIN"
cat "$HOME/.cache/nicoos/emergency.log" 2>&1
cat /var/log/nicoos-emergency.log 2>&1
echo "EMERGENCYLOG-END"
echo "HYPRLAND-VERSION-BEGIN"
Hyprland --version 2>&1 | head -5
start-hyprland --version 2>&1 | head -5
echo "HYPRLAND-VERSION-END"
echo "USERJOURNAL-BEGIN"
journalctl --user -b --no-pager 2>&1 | head -180
echo "USERJOURNAL-END"
echo "SYSTEMHYPR-BEGIN"
journalctl -b --no-pager 2>&1 | grep -i -E 'hypr|nicoos-session|emergency|sddm-helper|drm|gpu|segfault' | head -120
echo "SYSTEMHYPR-END"
