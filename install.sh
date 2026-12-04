#!/bin/bash
# Install Game Manager into the Omarchy shell, then make sure Steam, Proton,
# and the 32-bit graphics drivers are there so the first game can start.
# Safe to re-run.
set -euo pipefail

APP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PLUGIN_ID="game.manager"
PLUGIN_DIR="$HOME/.config/omarchy/plugins/$PLUGIN_ID"
MENU_EXT="${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/extensions/omarchy-menu.jsonc"
BINDINGS="${XDG_CONFIG_HOME:-$HOME/.config}/hypr/bindings.lua"
STEAM_ROOT="$HOME/.local/share/Steam"
PROTON_APP_ID=1493710

step() { printf '\n\033[1;36m==>\033[0m %s\n' "$*"; }
ok() { printf '    \033[32m✓\033[0m %s\n' "$*"; }
warn() { printf '    \033[33m!\033[0m %s\n' "$*"; }
interactive() { [[ -t 0 && -t 1 ]]; }
ask() {
  interactive || return 1
  local reply
  read -r -p "    $1 [Y/n] " reply
  [[ -z $reply || $reply =~ ^[Yy] ]]
}

have_proton() {
  compgen -G "$STEAM_ROOT/steamapps/common/Proton*/proton" >/dev/null ||
    compgen -G "$STEAM_ROOT/compatibilitytools.d/*/proton" >/dev/null
}

missing_lib32() {
  local gpus
  gpus="$(lspci 2>/dev/null | grep -iE 'VGA|3D|Display' || true)"
  if grep -qi nvidia <<<"$gpus" && [[ ! -e /usr/lib32/libGLX_nvidia.so.0 ]]; then echo nvidia; fi
  if grep -qi intel <<<"$gpus" && [[ ! -e /usr/lib32/libvulkan_intel.so ]]; then echo intel; fi
  if grep -qE 'AMD|ATI Technologies|Radeon|Advanced Micro Devices' <<<"$gpus" && [[ ! -e /usr/lib32/libvulkan_radeon.so ]]; then echo amd; fi
  return 0
}

step "Command"
mkdir -p "$HOME/.local/bin"
chmod +x "$APP_DIR/bin/game-manager" "$APP_DIR/game_manager.py"
ln -sfn "$APP_DIR/bin/game-manager" "$HOME/.local/bin/game-manager"
ok "~/.local/bin/game-manager"

step "Omarchy plugin"
mkdir -p "$PLUGIN_DIR"
if [[ $APP_DIR != "$(cd "$PLUGIN_DIR" && pwd)" ]]; then
  cp "$APP_DIR/manifest.json" "$APP_DIR/GameManager.qml" "$APP_DIR/game_manager.py" "$APP_DIR/store.py" "$APP_DIR/semantic.py" "$PLUGIN_DIR/"
  mkdir -p "$PLUGIN_DIR/docs"
  cp "$APP_DIR/docs/icon.svg" "$PLUGIN_DIR/docs/"
fi
chmod +x "$PLUGIN_DIR/game_manager.py"
rm -rf "$PLUGIN_DIR/__pycache__"
omarchy-shell shell rescanPlugins >/dev/null 2>&1 || true
sleep 0.4
omarchy plugin enable "$PLUGIN_ID"
ok "$PLUGIN_ID enabled"

step "Omarchy menu"
mkdir -p "$(dirname "$MENU_EXT")"
[[ -f $MENU_EXT ]] || printf '{\n}\n' >"$MENU_EXT"
python3 - "$MENU_EXT" <<'PY'
import pathlib, re, sys
path = pathlib.Path(sys.argv[1])
snippet = '''  "trigger.games.game-manager": {"icon":"\uf11b","label":"Game Manager","action":"omarchy-shell shell summon game.manager '{}'","description":"Store, library, and one-click install for Windows games"},
'''
text = path.read_text()
text = re.sub(r'^[ \t]*"trigger\.games\.game-manager".*\n?', "", text, flags=re.M)
idx = text.rfind("}")
if idx < 0:
    path.write_text("{\n" + snippet + "}\n")
else:
    inner = text[:idx]
    probe = re.sub(r"//.*?$", "", inner, flags=re.M)
    probe = re.sub(r"/\*.*?\*/", "", probe, flags=re.S).rstrip()
    comma = ",\n" if re.search(r'[}\]"\d]\s*$', probe) and not probe.endswith(",") and not probe.endswith("{") else ""
    path.write_text(inner.rstrip() + comma + "\n" + snippet + "}\n")
PY
# The menu entry is the one launcher entry; an older version also added a .desktop file.
rm -f "$HOME/.local/share/applications/game-manager.desktop"
ok "Trigger → Games → Game Manager"

step "Hotkey"
if [[ -f $BINDINGS ]] && ! grep -q 'game.manager' "$BINDINGS"; then
  cp "$BINDINGS" "$BINDINGS.bak.$(date +%s)"
  printf '\n-- Game Manager: open it from anywhere, even over a running game\no.bind("SUPER + CTRL + G", "Game Manager", "omarchy-shell shell toggle game.manager '"'"'{}'"'"'")\n' >>"$BINDINGS"
  hyprctl reload >/dev/null 2>&1 || true
fi
ok "Super + Ctrl + G opens Game Manager"

step "Display tools"
if command -v xrandr >/dev/null; then
  ok "xrandr is installed"
elif command -v pacman >/dev/null && ask "xorg-xrandr keeps fullscreen games on the right display. Install it now?"; then
  sudo pacman -S --needed --noconfirm xorg-xrandr
  ok "xorg-xrandr installed"
else
  warn "xrandr is missing. Install xorg-xrandr for multi-monitor fullscreen placement."
fi

step "Steam"
if command -v steam >/dev/null; then
  ok "Steam is installed"
elif command -v omarchy-install-gaming-steam >/dev/null && ask "Steam is needed to run Windows games. Install it now? (asks for your password)"; then
  omarchy-install-gaming-steam
  ok "Steam installed"
else
  warn "Steam is not installed. Run omarchy-install-gaming-steam, or press Set up Steam in Game Manager."
fi

step "32-bit graphics drivers"
mapfile -t MISSING < <(missing_lib32)
if ((${#MISSING[@]} == 0)); then
  ok "Installed for every GPU"
elif command -v omarchy-install-gaming-gpu-lib32 >/dev/null && ask "Old games need 32-bit drivers for ${MISSING[*]}. Install them now? (asks for your password)"; then
  omarchy-install-gaming-gpu-lib32
  ok "32-bit drivers installed"
else
  warn "Missing for ${MISSING[*]}. Run omarchy-install-gaming-gpu-lib32 before playing."
fi

step "Proton"
if have_proton; then
  ok "Proton is installed"
elif command -v steam >/dev/null; then
  setsid steam "steam://install/$PROTON_APP_ID" >/dev/null 2>&1 &
  warn "Steam is opening to install Proton Experimental. Sign in if asked, then press Install."
  if interactive; then
    printf '    Waiting for Proton. Press Enter to skip; Game Manager will finish this later.\n'
    for _ in $(seq 1 180); do
      have_proton && break
      read -r -t 5 -n 1 && break || true
    done
  fi
  have_proton && ok "Proton is installed" || warn "Proton is not ready yet. Game Manager shows Proton ready once Steam finishes."
else
  warn "Install Steam first, then run this script again to add Proton."
fi

printf '\n\033[1;32mDone.\033[0m Press \033[1mSuper + Ctrl + G\033[0m, open \033[1mTrigger → Games → Game Manager\033[0m, or run \033[1mgame-manager\033[0m.\n'
