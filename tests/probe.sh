#!/bin/sh
set -u
echo "PROBE uid=$(id -u) user=$(id -un)"
echo "PROBE wayland=${WAYLAND_DISPLAY:-none} hypr=${HYPRLAND_INSTANCE_SIGNATURE:-none}"
echo "PROBE XDG_RUNTIME_DIR=${XDG_RUNTIME_DIR:-none}"
pgrep -a Hyprland | head -3
pgrep -a nicoos-shell | head -3
hyprctl version 2>&1 | head -5
gdbus call --session --dest dev.nicoos.Api --object-path /dev/nicoos/Api \
  --method dev.nicoos.Api.GetVersion 2>&1 | head -3
