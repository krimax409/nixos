#!/usr/bin/env bash

if pgrep -x audacious > /dev/null; then
    pkill -x audacious
else
    if [ -n "${HYPRLAND_INSTANCE_SIGNATURE-}" ]; then
        hyprctl dispatch exec "[workspace 5 silent] audacious -t ~/Music/playlist"
    else
        runbg audacious -t ~/Music/playlist
    fi
    sleep 0.5
    audtool playlist-repeat-status | grep -q "on" || audtool playlist-repeat-toggle
    audtool playlist-shuffle-status | grep -q "on" || audtool playlist-shuffle-toggle
fi
