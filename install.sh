#!/bin/bash
# Arkeko installer. Run as your normal user, it asks for sudo when needed.
set -e
cd "$(dirname "$0")"
[ "$EUID" -ne 0 ] || { echo "Run this without sudo."; exit 1; }
stamp=$(date +%Y%m%d-%H%M%S)
backup="$HOME/.arkeko-backup-$stamp"
mkdir -p "$backup"

sudo pacman -S --needed quickshell hyprland hyprpaper hyprlock hyprsunset hyprpolkitagent \
    kitty dolphin rofi qt6-5compat python curl file matugen \
    brightnessctl networkmanager bluez bluez-utils upower pipewire pipewire-pulse wireplumber playerctl inxi entr \
    grim slurp wl-clipboard cliphist libnotify ttf-nerd-fonts-symbols ttf-dejavu xdg-utils

# keep a copy of anything we are about to replace
save() { if [ -e "$1" ]; then cp -r "$1" "$backup/"; fi; }
save /arkeko-shell
save "$HOME/.config/arkeko"
save "$HOME/.config/hypr"

sudo rm -rf /arkeko-shell
sudo cp -r arkeko-shell /arkeko-shell

mkdir -p "$HOME/.config/arkeko/skins" "$HOME/.config/hypr" "$HOME/.config/kitty" "$HOME/Wallpapers"
cp -r skins/. "$HOME/.config/arkeko/skins/"
if [ ! -f "$HOME/.config/arkeko/settings.json" ]; then
    echo '{ "skin": "cozy-warmth" }' > "$HOME/.config/arkeko/settings.json"
fi

cp hyprland.lua "$HOME/.config/hypr/hyprland.lua"
[ -f "$HOME/.config/hypr/hyprpaper.conf" ] || cp hyprpaper.conf "$HOME/.config/hypr/"
if [ ! -f "$HOME/.config/hypr/hyprlock.conf" ]; then
    cat > "$HOME/.config/hypr/hyprlock.conf" <<'LOCK'
background {
    path = screenshot
    blur_passes = 3
    brightness = 0.6
}
input-field {
    size = 280, 52
    position = 0, -40
    halign = center
    valign = center
}
LOCK
fi

grep -qx "include arkeko-colors.conf" "$HOME/.config/kitty/kitty.conf" 2>/dev/null \
    || printf '\ninclude arkeko-colors.conf\n' >> "$HOME/.config/kitty/kitty.conf"
grep -q "^background_opacity" "$HOME/.config/kitty/kitty.conf" \
    || echo "background_opacity 0.85" >> "$HOME/.config/kitty/kitty.conf"

sudo systemctl enable --now bluetooth || echo "Bluetooth service not started."

echo "Done. Old files are in $backup. Log out and back in."#!/bin/bash
# Arkeko installer. Run as your normal user, it asks for sudo when needed.
set -e
cd "$(dirname "$0")"
[ "$EUID" -ne 0 ] || { echo "Run this without sudo."; exit 1; }
stamp=$(date +%Y%m%d-%H%M%S)
backup="$HOME/.arkeko-backup-$stamp"
mkdir -p "$backup"

sudo pacman -S --needed quickshell hyprland hyprpaper hyprlock hyprsunset hyprpolkitagent \
    kitty dolphin rofi qt6-5compat python curl file matugen \
    brightnessctl networkmanager bluez bluez-utils upower pipewire wireplumber playerctl inxi entr \
    grim slurp wl-clipboard cliphist libnotify ttf-nerd-fonts-symbols ttf-dejavu xdg-utils

# keep a copy of anything we are about to replace
save() { if [ -e "$1" ]; then cp -r "$1" "$backup/"; fi; }
save /arkeko-shell
save "$HOME/.config/arkeko"
save "$HOME/.config/hypr"

sudo rm -rf /arkeko-shell
sudo cp -r arkeko-shell /arkeko-shell

mkdir -p "$HOME/.config/arkeko/skins" "$HOME/.config/hypr" "$HOME/.config/kitty" "$HOME/Wallpapers"
cp -r skins/. "$HOME/.config/arkeko/skins/"
if [ ! -f "$HOME/.config/arkeko/settings.json" ]; then
    echo '{ "skin": "cozy-warmth" }' > "$HOME/.config/arkeko/settings.json"
fi

cp hyprland.lua "$HOME/.config/hypr/hyprland.lua"
[ -f "$HOME/.config/hypr/hyprpaper.conf" ] || cp hyprpaper.conf "$HOME/.config/hypr/"
if [ ! -f "$HOME/.config/hypr/hyprlock.conf" ]; then
    cat > "$HOME/.config/hypr/hyprlock.conf" <<'LOCK'
background {
    path = screenshot
    blur_passes = 3
    brightness = 0.6
}
input-field {
    size = 280, 52
    position = 0, -40
    halign = center
    valign = center
}
LOCK
fi

grep -qx "include arkeko-colors.conf" "$HOME/.config/kitty/kitty.conf" 2>/dev/null \
    || printf '\ninclude arkeko-colors.conf\n' >> "$HOME/.config/kitty/kitty.conf"
grep -q "^background_opacity" "$HOME/.config/kitty/kitty.conf" \
    || echo "background_opacity 0.85" >> "$HOME/.config/kitty/kitty.conf"

sudo systemctl enable --now bluetooth || echo "Bluetooth service not started."

echo "Done. Old files are in $backup. Log out and back in."#!/bin/bash
# Arkeko installer. Run as your normal user, it asks for sudo when needed.
set -e
cd "$(dirname "$0")"
[ "$EUID" -ne 0 ] || { echo "Run this without sudo."; exit 1; }
stamp=$(date +%Y%m%d-%H%M%S)
backup="$HOME/.arkeko-backup-$stamp"
mkdir -p "$backup"

sudo pacman -S --needed quickshell hyprland hyprpaper hyprsunset hyprpolkitagent \
    kitty dolphin rofi qt6-5compat python curl file matugen \
    brightnessctl networkmanager bluez bluez-utils upower pipewire wireplumber playerctl inxi entr \
    grim slurp wl-clipboard cliphist libnotify ttf-nerd-fonts-symbols ttf-dejavu

# keep a copy of anything we are about to replace
save() { if [ -e "$1" ]; then cp -r "$1" "$backup/"; fi; }
save /arkeko-shell
save "$HOME/.config/arkeko"
save "$HOME/.config/hypr"

sudo rm -rf /arkeko-shell
sudo cp -r arkeko-shell /arkeko-shell

mkdir -p "$HOME/.config/arkeko/skins" "$HOME/.config/hypr" "$HOME/.config/kitty" "$HOME/Wallpapers"
cp -r skins/. "$HOME/.config/arkeko/skins/"
if [ ! -f "$HOME/.config/arkeko/settings.json" ]; then
    echo '{ "skin": "cozy-warmth" }' > "$HOME/.config/arkeko/settings.json"
fi

cp hyprland.lua "$HOME/.config/hypr/hyprland.lua"
[ -f "$HOME/.config/hypr/hyprpaper.conf" ] || cp hyprpaper.conf "$HOME/.config/hypr/"
grep -qx "include arkeko-colors.conf" "$HOME/.config/kitty/kitty.conf" 2>/dev/null \
    || printf '\ninclude arkeko-colors.conf\n' >> "$HOME/.config/kitty/kitty.conf"
grep -q "^background_opacity" "$HOME/.config/kitty/kitty.conf" \
    || echo "background_opacity 0.85" >> "$HOME/.config/kitty/kitty.conf"

sudo systemctl enable --now networkmanager bluetooth || echo "Bluetooth service not started."

echo "Done. Old files are in $backup. Log out and back in."
