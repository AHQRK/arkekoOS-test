#!/bin/bash
# Material 3 colors from a wallpaper into cozy-warmth
# use: colors.sh [picture]   (no picture = newest one in ~/Wallpapers)
here="$(cd "$(dirname "$0")" && pwd)"
skin="$HOME/.config/arkeko/skins/cozy-warmth"
wall="${1:-$(ls -t "$HOME"/Wallpapers/* 2>/dev/null | head -1)}"
[ -f "$wall" ] || { echo "No picture found. Use: $0 /path/to/picture"; exit 1; }

config=$(mktemp)
cat > "$config" <<CONFIG
[config]
[templates.arkeko]
input_path = "$here/matugen/skin.json"
output_path = "$skin/material.json"
[templates.kitty]
input_path = "$here/matugen/kitty.conf"
output_path = "$HOME/.config/kitty/arkeko-colors.conf"
post_hook = "pkill -USR1 -x kitty || true"
CONFIG
matugen image "$wall" -c "$config" -m dark -t scheme-vibrant --source-color-index 0 || matugen image "$wall" -c "$config" -m dark -t scheme-vibrant || exit 1

# amber switch: keep the hand-picked colors
[ -f "$skin/amber.flag" ] && cp "$skin/amber.json" "$skin/material.json"

# lay the new colors over skin.json, keeping your sizes and speeds
python3 - "$skin" <<'PY'
import json, sys
folder = sys.argv[1]
theme = json.load(open(folder + "/skin.json"))
theme.update(json.load(open(folder + "/material.json")))
open(folder + "/skin.json", "w").write(json.dumps(theme, indent=2))
PY
