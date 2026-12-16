#!/bin/sh
# Opening the window can restart the idle countdown while the saver is running.
systemctl --user is-active --quiet noctalia-cmatrix.service && exit 0
# Report mouse motion as terminal input so cmatrix -s exits on movement or a key.
# Restore the previous cursor timeout when Ghostty exits.
timeout=$(hyprctl -j getoption cursor:inactive_timeout | python3 -c 'import json,sys; print(float(json.load(sys.stdin)["float"]))') || exit 1
exec systemd-run --user --collect --unit=noctalia-cmatrix --setenv=WAYLAND_DISPLAY \
    --setenv=HYPRLAND_INSTANCE_SIGNATURE \
    --property="ExecStartPre=/usr/bin/hyprctl eval 'hl.config({ cursor = { inactive_timeout = 0.5 } })'" \
    --property="ExecStopPost=/usr/bin/hyprctl eval 'hl.config({ cursor = { inactive_timeout = $timeout } })'" \
    ghostty --gtk-single-instance=false --fullscreen=true \
    --background-opacity=0.7 --background-opacity-cells=true --confirm-close-surface=false \
    -e sh -c 'sleep 0.6; printf "\033[?1003h"; exec cmatrix -s'
