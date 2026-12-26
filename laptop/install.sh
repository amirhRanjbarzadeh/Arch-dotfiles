#!/usr/bin/env bash
# Battery settings for my ASUS laptop, as a TLP drop-in. Safe to re-run.
#
# - Stops charging at 80%, which slows battery wear. For a full charge before a
#   trip: sudo tlp fullcharge (lasts until the next reboot or tlp start).
# - Lets the NVIDIA GPU power down while idle. TLP skips the nvidia driver by
#   default, which leaves the GPU on all the time.
#
# Undo: sudo rm /etc/tlp.d/50-laptop.conf, then reboot.
set -euo pipefail

if ! command -v tlp >/dev/null; then
    sudo pacman -S --needed tlp
fi

# The GPU, its HDMI audio and the PCIe port above them: power is only cut once
# all of them sleep.
gpu=""
pm_devices=()
for dev in /sys/bus/pci/devices/*; do
    if [[ $(<"$dev/vendor") == 0x10de && $(<"$dev/class") == 0x03* ]]; then
        gpu=$dev
        pm_devices+=("$(basename "$(dirname "$(readlink -f "$dev")")")")
        for part in "${dev%.*}".*; do pm_devices+=("$(basename "$part")"); done
        break
    fi
done
# TLP wants addresses the way lspci prints them, without the 0000: domain.
enable="${pm_devices[*]#0000:}"

{
    echo "# Written by dotfiles/laptop/install.sh"
    echo "# ASUS only has a stop threshold; TLP wants 0 for the missing start one."
    echo "START_CHARGE_THRESH_BAT0=0"
    echo "STOP_CHARGE_THRESH_BAT0=80"
    if [ -n "$gpu" ]; then
        echo "# NVIDIA GPU, its audio device and PCIe port"
        echo "RUNTIME_PM_ENABLE=\"$enable\""
    fi
} | sudo install -Dm644 /dev/stdin /etc/tlp.d/50-laptop.conf

sudo systemctl enable --now tlp
sudo tlp start

echo
echo "Charge limit: $(cat /sys/class/power_supply/BAT0/charge_control_end_threshold)%"
if [ -n "$gpu" ]; then
    # Don't check with nvidia-smi: running it wakes the GPU.
    for _ in {1..20}; do
        [ "$(<"$gpu/power/runtime_status")" = suspended ] && break
        sleep 1
    done
    echo "NVIDIA GPU:   $(<"$gpu/power/runtime_status") (\"suspended\" means it's asleep)"
fi
