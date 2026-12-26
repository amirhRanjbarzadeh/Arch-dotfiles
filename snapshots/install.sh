#!/usr/bin/env bash
# Snapshots the system around every pacman transaction, so a bad update can be
# undone. Safe to re-run. See "Snapshots" in the README for restoring.
#
# snapper keeps the snapshots and snap-pac takes them. /boot is a separate FAT
# partition that btrfs can't snapshot, so two pacman hooks first copy it to
# /.bootbackup: every snapshot then carries the kernel that matches its modules.
#
# /home isn't included: this undoes updates, it isn't a backup of your files.
set -euo pipefail

if [ "$(findmnt -no FSTYPE /)" != btrfs ]; then
    echo "/ isn't btrfs, so it can't be snapshotted" >&2
    exit 1
fi

sudo pacman -S --needed snapper snap-pac rsync

if sudo test -e /etc/snapper/configs/root; then
    echo "  have the snapper config"
else
    sudo snapper -c root create-config /
fi
# Only around updates (no hourly ones), keeping the newest 20.
sudo snapper -c root set-config TIMELINE_CREATE=no NUMBER_CLEANUP=yes NUMBER_LIMIT=20 NUMBER_LIMIT_IMPORTANT=10
sudo systemctl enable --now snapper-cleanup.timer

# Hooks run in name order: before snap-pac's 05-snap-pac-pre and zz-snap-pac-post.
# FAT stores times in 2 s steps, hence --modify-window.
backup='mountpoint -q /boot || exit 0; rsync -a --delete --modify-window=1 /boot/ /.bootbackup/'
write_hook() { # file when
    sudo install -Dm644 /dev/stdin "/etc/pacman.d/hooks/$1" <<HOOK
[Trigger]
Operation = Install
Operation = Upgrade
Operation = Remove
Type = Package
Target = *

[Action]
Description = Copying /boot for the snapshot...
When = $2
Exec = /usr/bin/bash -c '$backup'
HOOK
}
write_hook 04-bootbackup-pre.hook PreTransaction
write_hook zy-bootbackup-post.hook PostTransaction

# A first snapshot to go back to, before any update.
sudo bash -c "$backup"
sudo snapper -c root create --cleanup-algorithm number --description "snapshots set up"
sudo snapper -c root list
