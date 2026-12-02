#!/bin/bash
# Remove the Game Manager launcher and menu entry.
# The library in ~/.config/game-manager is kept.
set -uo pipefail

MENU_EXT="${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/extensions/omarchy-menu.jsonc"
PLUGIN_DIR="$HOME/.config/omarchy/plugins/game.manager"

omarchy plugin disable game.manager 2>/dev/null || true
rm -f "$HOME/.local/bin/game-manager" "$HOME/.local/share/applications/game-manager.desktop"

if [[ ! -d $PLUGIN_DIR/.git ]]; then
  rm -rf "$PLUGIN_DIR"
fi

if [[ -f $MENU_EXT ]]; then
  python3 - "$MENU_EXT" <<'PY'
import pathlib, re, sys
path = pathlib.Path(sys.argv[1])
text = path.read_text()
text = re.sub(r',\s*"trigger\.games\.game-manager"\s*:\s*\{.*?\}\s*', "\n", text, flags=re.S)
text = re.sub(r'"trigger\.games\.game-manager"\s*:\s*\{.*?\}\s*,?\s*', "", text, flags=re.S)
path.write_text(text)
PY
fi

BINDINGS="${XDG_CONFIG_HOME:-$HOME/.config}/hypr/bindings.lua"
if [[ -f $BINDINGS ]] && grep -q 'game.manager' "$BINDINGS"; then
  sed -i '/-- Game Manager: open it from anywhere/d; /game\.manager/d' "$BINDINGS"
  hyprctl reload >/dev/null 2>&1 || true
fi

printf 'Game Manager removed. The library in ~/.config/game-manager was kept.\n'
