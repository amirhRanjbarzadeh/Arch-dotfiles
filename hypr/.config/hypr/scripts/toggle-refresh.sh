#!/bin/sh
# Toggle the laptop panel between 60 Hz and 144 Hz at runtime.
# The change is not saved: monitors.lua (60 Hz) applies again on reload/login.
#
# Usage: toggle-refresh.sh [output] [60|144]
# With no rate given it flips to the other one.

output=${1:-eDP-1}
rate=$2

current=$(hyprctl monitors -j | jq -r --arg o "$output" \
    '.[] | select(.name == $o) | .refreshRate | floor')
[ -n "$current" ] || { notify-send "Refresh rate" "$output not found"; exit 1; }

if [ -z "$rate" ]; then
    if [ "$current" -ge 100 ]; then rate=60; else rate=144; fi
fi

hyprctl eval "hl.monitor({ output = \"$output\", mode = \"1920x1080@${rate}hz\", position = \"auto\", scale = \"1\" })" >/dev/null

notify-send -t 2000 "Refresh rate" "$output: ${current} Hz → ${rate} Hz"
