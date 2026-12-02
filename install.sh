#!/bin/bash
# Install Game Manager into the Omarchy shell.
# Safe to re-run.
set -euo pipefail

APP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PLUGIN_ID="game.manager"
PLUGIN_DIR="$HOME/.config/omarchy/plugins/$PLUGIN_ID"
MENU_EXT="${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/extensions/omarchy-menu.jsonc"

step() { printf '\n\033[1;36m==>\033[0m %s\n' "$*"; }
ok() { printf '    \033[32m✓\033[0m %s\n' "$*"; }

step "Command"
mkdir -p "$HOME/.local/bin" "$HOME/.local/share/applications"
chmod +x "$APP_DIR/bin/game-manager" "$APP_DIR/game_manager.py"
ln -sfn "$APP_DIR/bin/game-manager" "$HOME/.local/bin/game-manager"
ok "~/.local/bin/game-manager"

step "Omarchy plugin"
mkdir -p "$PLUGIN_DIR"
cp "$APP_DIR/manifest.json" "$APP_DIR/GameManager.qml" "$APP_DIR/game_manager.py" "$APP_DIR/store.py" "$PLUGIN_DIR/"
chmod +x "$PLUGIN_DIR/game_manager.py"
omarchy-shell shell rescanPlugins >/dev/null 2>&1 || true
sleep 0.4
omarchy plugin enable "$PLUGIN_ID"
ok "$PLUGIN_ID enabled"

step "Omarchy menu"
mkdir -p "$(dirname "$MENU_EXT")"
if [[ ! -f $MENU_EXT ]]; then
  printf '{\n}\n' >"$MENU_EXT"
fi
if ! grep -q '"trigger.games.game-manager"' "$MENU_EXT"; then
  python3 - "$MENU_EXT" <<'PY'
import pathlib, re, sys
path = pathlib.Path(sys.argv[1])
snippet = '''  "trigger.games.game-manager": {"icon":"","label":"Game Manager","action":"omarchy-shell shell summon game.manager '{}'","description":"Play games with Proton, fullscreen, required files, and logs"},
'''
text = path.read_text()
idx = text.rfind("}")
if idx < 0:
    path.write_text("{\n" + snippet + "}\n")
else:
    inner = text[:idx]
    probe = re.sub(r"//.*?$", "", inner, flags=re.M)
    probe = re.sub(r"/\*.*?\*/", "", probe, flags=re.S).rstrip()
    comma = ",\n" if re.search(r'[:\]]\s*$', probe) else ""
    path.write_text(inner.rstrip() + comma + "\n" + snippet + "}\n")
PY
fi
ok "Trigger → Games → Game Manager"

step "Hotkey"
BINDINGS="${XDG_CONFIG_HOME:-$HOME/.config}/hypr/bindings.lua"
if [[ -f $BINDINGS ]] && ! grep -q 'game.manager' "$BINDINGS"; then
  cp "$BINDINGS" "$BINDINGS.bak.$(date +%s)"
  printf '\n-- Game Manager: open it from anywhere, even over a running game\no.bind("SUPER + CTRL + G", "Game Manager", "omarchy-shell shell toggle game.manager '"'"'{}'"'"'")\n' >>"$BINDINGS"
  hyprctl reload >/dev/null 2>&1 || true
fi
ok "Super + Ctrl + G opens Game Manager"

step "App launcher"
cat >"$HOME/.local/share/applications/game-manager.desktop" <<EOF
[Desktop Entry]
Name=Game Manager
Comment=Play games with Proton, fullscreen, required files, and logs
Exec=$HOME/.local/bin/game-manager
Icon=input-gaming
Terminal=false
Type=Application
Categories=Game;
EOF
ok "Game Manager in the app launcher"

printf '\n\033[1;32mDone.\033[0m Open \033[1mTrigger → Games → Game Manager\033[0m or run \033[1mgame-manager\033[0m.\n'
