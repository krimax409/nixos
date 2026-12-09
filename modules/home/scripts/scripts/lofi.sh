#!/usr/bin/env bash
# Включить/выключить lofi-стрим. Ищем именно этот mpv, а не mpvpaper.

stream='https://www.youtube.com/live/jfKfPfyJRdk'
if pgrep -f "mpv --no-video $stream" > /dev/null; then
    pkill -f "mpv --no-video $stream"
else
    runbg mpv --no-video "$stream"
fi
