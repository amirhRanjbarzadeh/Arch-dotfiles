#!/usr/bin/env bash
# Sets up these dotfiles on an Arch machine. Safe to re-run: every step skips
# what's already done.
#
#   ./install.sh                  packages, zsh extras, folders, services, stow
#   ./install.sh --skip-packages  everything but pacman
#   ./install.sh --sddm           also install the "island" login screen (sddm/install.sh)
#   ./install.sh --apps           also install my everyday apps (some from the AUR), tlp and ufw
#   ./install.sh --snapshots      also snapshot the system around updates (snapshots/install.sh)
#   ./install.sh --laptop         also limit charging to 80% and let the NVIDIA GPU sleep (laptop/install.sh)
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
skip_packages=false
with_sddm=false
with_apps=false
with_snapshots=false
with_laptop=false
for arg in "$@"; do
    case $arg in
        --skip-packages) skip_packages=true ;;
        --sddm) with_sddm=true ;;
        --apps) with_apps=true ;;
        --snapshots) with_snapshots=true ;;
        --laptop) with_laptop=true ;;
        -h|--help) sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'; exit ;;
        *) echo "unknown option: $arg (see --help)" >&2; exit 1 ;;
    esac
done

step() { printf '\n\033[1;35m==>\033[0m \033[1m%s\033[0m\n' "$*"; }

# ==========================================
# PACKAGES (all from the official repos; only --apps uses the AUR)
# ==========================================

packages=(
    # Hyprland and its helpers
    hyprland hyprpaper hypridle hyprlock hyprsunset hyprpicker hyprpolkitagent hyprshutdown
    xdg-desktop-portal-hyprland xdg-desktop-portal-gtk qt5-wayland qt6-wayland gnome-keyring
    # The bar (quickshell) and what its services talk to
    quickshell pipewire pipewire-pulse wireplumber rtkit networkmanager bluez bluez-utils upower
    brightnessctl libnotify ffmpeg jq python python-dbus python-gobject
    # Clipboard, screenshots, recording
    wl-clipboard cliphist grim slurp swappy wf-recorder
    # Terminal and shell
    kitty zsh fzf zoxide eza bat ttf-jetbrains-mono-nerd
    # Persian and other scripts (fontconfig/ prefers them)
    noto-fonts
    # Neovim (LazyVim): search, git UI, treesitter parsers, and npm for Mason's language servers
    neovim ripgrep fd lazygit tree-sitter-cli gcc unzip curl nodejs npm
    # Login screen (only used with --sddm)
    sddm xorg-xrandr xorg-setxkbmap
    # Apps the keybinds open (hypr/programs.lua)
    firefox dolphin
    # Images and archives opened from Dolphin
    gwenview ark xdg-utils
    # Apps follow the wallpaper theme: Qt6 (Dolphin) and Qt5 (VLC) through qt6ct/qt5ct
    # with the Breeze style, GTK through adw-gtk3
    qt6ct qt5ct breeze breeze5 breeze-icons adw-gtk-theme
    # This script
    git stow
)

# --apps: not needed by the desktop itself.
apps=(
    nextcloud-client telegram-desktop obsidian libreoffice-fresh obs-studio qbittorrent
    spotify-launcher vlc vlc-plugins-all pavucontrol remmina freerdp btop fastfetch
    # VPN connections and the tray applet
    network-manager-applet networkmanager-l2tp strongswan
    noto-fonts-emoji flatpak
    # Battery life, firewall, package cache cleanup
    tlp ufw pacman-contrib
)
# visual-studio-code-bin is what SUPER+C opens.
aur_apps=(visual-studio-code-bin claude-code claude-desktop miniconda3 ttf-ms-fonts)
flatpak_apps=(com.bilingify.readest)

if ! $skip_packages; then
    step "Installing packages"
    sudo pacman -S --needed "${packages[@]}"
fi

if $with_apps && ! $skip_packages; then
    step "Installing apps"
    sudo pacman -S --needed base-devel "${apps[@]}"
    if ! command -v yay >/dev/null; then
        # yay's own cache folder, so it finds the build again for updates.
        yay_dir=$HOME/.cache/yay/yay-bin
        [ -d "$yay_dir" ] || git clone https://aur.archlinux.org/yay-bin.git "$yay_dir"
        (cd "$yay_dir" && makepkg -si)
    fi
    yay -S --needed "${aur_apps[@]}"
    flatpak install -y --or-update flathub "${flatpak_apps[@]}"
fi

# ==========================================
# ZSH: oh-my-zsh, powerlevel10k, plugins (.zshrc expects them here)
# ==========================================

step "Setting up oh-my-zsh"
omz=$HOME/.oh-my-zsh
custom=${ZSH_CUSTOM:-$omz/custom}

clone() { # url dest
    if [ -d "$2" ]; then
        echo "  have $(basename "$2")"
    else
        git clone --depth=1 "$1" "$2"
    fi
}

clone https://github.com/ohmyzsh/ohmyzsh.git "$omz"
clone https://github.com/romkatv/powerlevel10k.git "$custom/themes/powerlevel10k"
for plugin in zsh-autosuggestions zsh-syntax-highlighting; do
    # Older setups keep them in oh-my-zsh's own plugins folder; that's fine too.
    if [ -d "$omz/plugins/$plugin" ]; then
        echo "  have $plugin"
    else
        clone "https://github.com/zsh-users/$plugin.git" "$custom/plugins/$plugin"
    fi
done

if [ "$(getent passwd "$USER" | cut -d: -f7)" != "$(command -v zsh)" ]; then
    echo "  making zsh your login shell"
    chsh -s "$(command -v zsh)"
fi

# ==========================================
# FOLDERS the shell and keybinds write to
# ==========================================

step "Creating folders"
# Wallpapers: the picker lists this folder. Screenshots and Screencasts: keybinds and the recorder.
mkdir -pv "$HOME/Pictures/Wallpapers" "$HOME/Pictures/Screenshots" "$HOME/Videos/Screencasts"

# ==========================================
# SERVICES
# ==========================================

step "Enabling services"
units=(NetworkManager bluetooth)
if $with_apps; then units+=(tlp paccache.timer); fi
for unit in "${units[@]}"; do
    if systemctl is-enabled --quiet "$unit" 2>/dev/null; then
        echo "  $unit already enabled"
    else
        sudo systemctl enable --now "$unit"
    fi
done
# Blocks incoming connections by default; rules of your own aren't in this repo.
if $with_apps && ! systemctl is-enabled --quiet ufw 2>/dev/null; then
    sudo systemctl enable --now ufw
    sudo ufw --force enable
fi

# ==========================================
# STOW: link each package's files into $HOME
# ==========================================

step "Linking dotfiles"
stow_packages=(hypr kitty quickshell zsh nvim qt gtk fontconfig)
cd "$here"
# Dry run first: stow refuses to overwrite real files, and says which ones.
if ! conflicts=$(stow -n -t "$HOME" "${stow_packages[@]}" 2>&1); then
    echo "$conflicts" >&2
    echo >&2
    echo "Move those files out of the way (they're your current configs), then re-run." >&2
    exit 1
fi
stow -v -t "$HOME" "${stow_packages[@]}"
# App colors (Qt, KDE, GTK): from the current wallpaper theme, or the static colors.
python3 -I "$here/quickshell/.config/quickshell/scripts/sync-app-theme.py"
# Dark GTK theme, and the dark preference Firefox, libadwaita and the portal read.
gsettings set org.gnome.desktop.interface gtk-theme adw-gtk3-dark || true
gsettings set org.gnome.desktop.interface color-scheme prefer-dark || true
gsettings set org.gnome.desktop.interface cursor-theme breeze_cursors || true
gsettings set org.gnome.desktop.interface cursor-size 24 || true

# Default apps: without these, folders open in kitty and images in Firefox.
xdg-mime default org.kde.dolphin.desktop inode/directory
xdg-mime default org.kde.gwenview.desktop image/{png,jpeg,gif,webp,avif,heif,jxl,bmp,tiff,svg+xml}
xdg-mime default org.kde.ark.desktop application/{zip,x-tar,gzip,x-compressed-tar,x-xz-compressed-tar,x-zstd-compressed-tar,x-7z-compressed,vnd.rar}

# ==========================================
# LOGIN SCREEN (optional)
# ==========================================

if $with_sddm; then
    step "Installing the login screen"
    "$here/sddm/install.sh"
    # Another display manager may own display-manager.service; swapping is your call.
    if ! systemctl is-enabled --quiet sddm 2>/dev/null; then
        if systemctl is-enabled --quiet display-manager 2>/dev/null; then
            echo "  another display manager is enabled; disable it, then: sudo systemctl enable sddm"
        else
            sudo systemctl enable sddm
        fi
    fi
fi

# ==========================================
# SNAPSHOTS (optional)
# ==========================================

if $with_snapshots; then
    step "Setting up snapshots"
    "$here/snapshots/install.sh"
fi

# ==========================================
# LAPTOP BATTERY (optional)
# ==========================================

if $with_laptop; then
    step "Setting up battery saving"
    "$here/laptop/install.sh"
fi

step "Done"
cat <<EOF
Next:
  - Put some images in ~/Pictures/Wallpapers, then SUPER+SHIFT+W to pick one
    (it themes the bar, borders, terminal and login screen).
  - Log out and start Hyprland$($with_sddm || echo ", or re-run with --sddm for the login screen").
EOF
if [ ! -x "$HOME/Applications/v2rayN/v2rayN" ]; then
    echo "  - v2rayN isn't in ~/Applications/v2rayN: unpack its release there, or drop it from hypr/autostart.lua."
fi
