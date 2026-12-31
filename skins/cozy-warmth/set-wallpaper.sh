#!/bin/bash
# set-wallpaper.sh picture : show it, then recolor the shell from it
skin="$HOME/.config/arkeko/skins/cozy-warmth"
[ -f "$1" ] || exit 1

# hyprpaper gets a copy with a proper ending, your pictures may not have one
kind=$(file -b --mime-type "$1"); kind=${kind#image/}
[ "$kind" = jpeg ] && kind=jpg
mkdir -p "$HOME/.cache/arkeko"
copy="$HOME/.cache/arkeko/wallpaper-$(date +%s).$kind"
rm -f "$HOME"/.cache/arkeko/wallpaper-*
cp "$1" "$copy"

printf 'splash = false\n\nwallpaper {\n    monitor =\n    path = %s\n    fit_mode = cover\n}\n' "$copy" > "$HOME/.config/hypr/hyprpaper.conf"

# restarting is steadier than changing it while it runs
pkill -x hyprpaper
for i in 1 2 3 4 5 6 7 8 9 10; do pgrep -x hyprpaper >/dev/null || break; sleep 0.2; done
setsid -f hyprpaper >"$HOME/.cache/arkeko/hyprpaper.log" 2>&1

bash "$skin/colors.sh" "$1"
