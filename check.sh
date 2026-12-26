#!/usr/bin/env bash
# Checks that this setup is complete and working. Changes nothing, needs no root.
#
#   ./check.sh        everything
#   ./check.sh -q     only problems and the summary
#
# FAIL: something is missing or broken. warn: worth a look. skip: optional part
# that isn't set up. Exits with 1 if anything failed.
set -uo pipefail

here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
quiet=false
case ${1:-} in
    -q) quiet=true ;;
    "") ;;
    *) sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
esac

passed=0 failed=0 warned=0
section() { $quiet || printf '\n\033[1m%s\033[0m\n' "$*"; }
ok() { passed=$((passed + 1)); $quiet || printf '  \033[32mok\033[0m    %s\n' "$*"; }
fail() { failed=$((failed + 1)); printf '  \033[31mFAIL\033[0m  %s\n' "$*"; }
warn() { warned=$((warned + 1)); printf '  \033[33mwarn\033[0m  %s\n' "$*"; }
skip() { $quiet || printf '  \033[2mskip  %s\033[0m\n' "$*"; }
# check "what" "how to fix it" command...
check() {
    local what=$1 fix=$2
    shift 2
    if "$@" >/dev/null 2>&1; then ok "$what"; else fail "$what${fix:+ → $fix}"; fi
}
enabled() { systemctl is-enabled --quiet "$1"; }

# The lists install.sh works from: packages, stow_packages.
packages=() stow_packages=()
# shellcheck disable=SC1090
source <(sed -n '/^packages=(/,/^)/p; /^stow_packages=(/p' "$here/install.sh")

# ==========================================
section "Packages and files"
# ==========================================

mapfile -t missing < <(pacman -T "${packages[@]}")
if [ ${#packages[@]} -eq 0 ]; then
    fail "couldn't read the package list from install.sh"
elif [ ${#missing[@]} -eq 0 ]; then
    ok "all ${#packages[@]} packages installed"
else
    fail "missing packages: ${missing[*]} → ./install.sh"
fi

for name in "${stow_packages[@]}"; do
    # A dry run says what stow would still have to link, or what's in the way.
    if ! plan=$(stow -n -v -d "$here" -t "$HOME" "$name" 2>&1); then
        fail "$name: a real file is in the way → stow -n -v -t ~ $name"
    elif grep -q '^LINK' <<<"$plan"; then
        fail "$name isn't fully linked → stow -t ~ $name"
    else
        ok "$name linked"
    fi
done

omz=$HOME/.oh-my-zsh
custom=${ZSH_CUSTOM:-$omz/custom}
check "oh-my-zsh and powerlevel10k" "./install.sh" test -d "$omz" -a -d "$custom/themes/powerlevel10k"
for plugin in zsh-autosuggestions zsh-syntax-highlighting; do
    check "$plugin" "./install.sh" test -d "$custom/plugins/$plugin" -o -d "$omz/plugins/$plugin"
done
check "zsh is your login shell" "chsh -s /usr/bin/zsh" grep -q '/zsh$' <(getent passwd "$USER")
# The apps SUPER+Return/B/E/C open.
while read -r app; do
    check "keybind app: $app" "install it, or change hypr/programs.lua" command -v "$app"
done < <(sed -nE 's/^ *(terminal|fileManager|browser|editor) *= *"([^" ]+).*/\2/p' "$here/hypr/.config/hypr/programs.lua")

# ==========================================
section "System"
# ==========================================

for unit in NetworkManager bluetooth; do
    check "$unit running" "sudo systemctl enable --now $unit" systemctl is-active --quiet "$unit"
done
for scope in --system --user; do
    units=$(systemctl "$scope" --failed --no-legend --plain | awk '{print $1}' | paste -sd' ')
    if [ -z "$units" ]; then ok "no failed ${scope#--} services"; else fail "failed ${scope#--} services: $units"; fi
done
check "sound server running" "systemctl --user restart pipewire" systemctl --user is-active --quiet pipewire
# Realtime priority comes from rtkit when PipeWire starts.
# shellcheck disable=SC2009 # pgrep can't filter threads by scheduling class
if ps -eLo cls,comm | grep -qE '^ *(RR|FF) +data-loop'; then
    ok "sound has realtime priority"
else
    warn "sound has no realtime priority → systemctl --user restart pipewire pipewire-pulse wireplumber"
fi
pacnew=$(find /etc -name '*.pacnew' 2>/dev/null | paste -sd' ')
if [ -z "$pacnew" ]; then ok "no unmerged .pacnew configs"; else warn "merge: $pacnew → sudo pacdiff"; fi

# ==========================================
section "Desktop session"
# ==========================================

if ! hyprctl version >/dev/null 2>&1; then
    skip "not running inside Hyprland"
else
    errors=$(hyprctl configerrors | grep -v '^$')
    if [ -z "$errors" ]; then ok "Hyprland config has no errors"; else fail "Hyprland config: $errors"; fi

    targets=$(qs ipc show 2>/dev/null)
    check "bar running" "SUPER+R" grep -q '^target bar' <<<"$targets"
    check "lock screen ready" "SUPER+R" grep -q '^target lock' <<<"$targets"
    check "Bluetooth pairing agent running" "SUPER+R" pgrep -u "$USER" -f 'scripts/bluetooth-agent\.py'
    for program in hyprpaper hyprpolkitagent wl-paste; do
        check "$program running" "log out and in" pgrep -u "$USER" "$program"
    done

    # hypridle only reads its config when it starts.
    if ! pid=$(pgrep -o -u "$USER" -x hypridle); then
        fail "hypridle isn't running, so nothing locks the screen → log out and in"
    elif [ $(($(date +%s) - $(ps -o etimes= -p "$pid"))) -lt "$(stat -Lc %Y "$HOME/.config/hypr/hypridle.conf")" ]; then
        warn "hypridle.conf changed since hypridle started → log out and in"
    else
        ok "hypridle running with the current config"
    fi

    if qs log 2>/dev/null | grep -q 'was built against Qt'; then
        warn "Quickshell was built for another Qt version → update once Arch rebuilds it"
    fi
fi

# ==========================================
section "Look and defaults"
# ==========================================

theme=$(gsettings get org.gnome.desktop.interface gtk-theme | tr -d "'")
check "GTK theme $theme exists" "./install.sh" test -d "/usr/share/themes/$theme" -o -d "$HOME/.themes/$theme"
font() { fc-match "$1" family | grep -q "^$2"; }
check "bar and terminal font" "install ttf-jetbrains-mono-nerd" font "JetBrainsMono Nerd Font" "JetBrainsMono"
check "Persian font" "install noto-fonts" font "sans-serif:lang=fa" "Noto Sans Arabic"
opens() { [ "$(xdg-mime query default "$1")" = "$2" ]; }
check "folders open in Dolphin" "./install.sh" opens inode/directory org.kde.dolphin.desktop
check "images open in Gwenview" "./install.sh" opens image/png org.kde.gwenview.desktop
check "archives open in Ark" "./install.sh" opens application/zip org.kde.ark.desktop
if [ -n "$(find "$HOME/Pictures/Wallpapers" -type f -print -quit 2>/dev/null)" ]; then
    ok "wallpapers to pick from"
else
    warn "no wallpapers in ~/Pictures/Wallpapers"
fi

# ==========================================
section "Optional parts"
# ==========================================

if enabled sddm 2>/dev/null; then
    check "login screen theme installed" "sddm/install.sh" test -f /usr/share/sddm/themes/island/Main.qml
    check "login screen Xsetup up to date" "sddm/install.sh" cmp "$here/sddm/Xsetup" /etc/sddm/Xsetup
else
    skip "login screen (./install.sh --sddm)"
fi

if pacman -Q snap-pac >/dev/null 2>&1; then
    check "snapper configured" "snapshots/install.sh" test -e /etc/snapper/configs/root
    check "old snapshots get cleaned up" "snapshots/install.sh" enabled snapper-cleanup.timer
    check "/boot copied into snapshots" "snapshots/install.sh" \
        test -e /etc/pacman.d/hooks/04-bootbackup-pre.hook -a -e /etc/pacman.d/hooks/zy-bootbackup-post.hook
else
    skip "snapshots (./install.sh --snapshots)"
fi

if [ -e /etc/tlp.d/50-laptop.conf ]; then
    check "TLP enabled" "sudo systemctl enable --now tlp" enabled tlp
    limit=$(cat /sys/class/power_supply/BAT0/charge_control_end_threshold 2>/dev/null)
    if [ "$limit" = 80 ]; then
        ok "charging stops at 80%"
    else
        warn "charge limit is ${limit:-unknown}%, not 80% → sudo tlp start (normal after tlp fullcharge)"
    fi
    # Only the setting: the GPU is rightly awake while something uses it.
    for dev in /sys/bus/pci/devices/*; do
        [[ $(<"$dev/vendor") == 0x10de && $(<"$dev/class") == 0x03* ]] || continue
        check "NVIDIA GPU may sleep (now: $(<"$dev/power/runtime_status"))" "sudo tlp start" \
            grep -qx auto "$dev/power/control"
    done
else
    skip "battery settings (./install.sh --laptop)"
fi

# ==========================================
section "Repo"
# ==========================================

if [ -z "$(git -C "$here" status --porcelain)" ]; then ok "everything committed"; else warn "uncommitted changes in $here"; fi
unpushed=$(git -C "$here" rev-list --count '@{upstream}..HEAD' 2>/dev/null)
if [ "$unpushed" = 0 ]; then ok "everything pushed"; else warn "${unpushed:-unknown number of} commits not pushed"; fi

printf '\n\033[1m%d ok, %d failed, %d warnings\033[0m\n' "$passed" "$failed" "$warned"
[ "$failed" -eq 0 ]
