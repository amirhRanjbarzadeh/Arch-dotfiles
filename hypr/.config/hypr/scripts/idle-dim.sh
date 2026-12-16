#!/bin/sh
# Idle dimming for hypridle, safer than `brightnessctl -s` / `-r`:
#   - the saved level is never overwritten while already dimmed, so a repeated
#     on-timeout can't make "restore" bring back the dim level;
#   - `restore --force` re-applies the saved level even after a normal restore,
#     for the screen-off resume, where DPMS coming back can leave the panel dim;
#   - the shell is told to skip its brightness OSD for these changes.
#
# Usage: idle-dim.sh dim     [device] [raw value]
#        idle-dim.sh restore [device] [--force]
# The device defaults to the screen backlight.

action=$1
device=$2
[ -n "$device" ] || device=$(brightnessctl -m -c backlight info | cut -d, -f1)
[ -n "$device" ] || exit 1

state="${XDG_RUNTIME_DIR:-/tmp}/idle-dim-$device"

# Ask the shell not to pop the brightness OSD (no-op if it isn't running).
quiet() {
    [ "$(brightnessctl -m -d "$device" info | cut -d, -f2)" = backlight ] &&
        qs ipc call brightness quiet >/dev/null 2>&1
}

case $action in
dim)
    target=${3:-10}
    # Already dimmed and not restored yet: keep the real level we saved.
    [ -f "$state" ] && [ "$(cut -d' ' -f2 "$state")" = dimmed ] && exit 0
    current=$(brightnessctl -d "$device" get) || exit 1
    echo "$current dimmed" >"$state"
    if [ "$current" -gt "$target" ]; then
        quiet
        brightnessctl -q -d "$device" set "$target"
    fi
    ;;
restore)
    [ -f "$state" ] || exit 0
    read -r saved mark <"$state"
    [ "$mark" = dimmed ] || [ "$3" = --force ] || exit 0
    echo "$saved restored" >"$state"
    quiet
    brightnessctl -q -d "$device" set "$saved"
    ;;
*)
    echo "usage: $0 dim|restore [device] [value|--force]" >&2
    exit 2
    ;;
esac
