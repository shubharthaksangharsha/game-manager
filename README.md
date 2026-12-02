# Game Manager

A Steam-style library for Windows games on [Omarchy](https://omarchy.org).
It launches them with the Proton copy Steam already installed. Each game
keeps fullscreen, resolution, the GPU, Proton DLL overrides, the files that
must sit beside the exe, and the Proton log.

![Game Manager over the desktop](docs/ui.jpg)

Fullscreen scales the game over the whole monitor. The game itself stays
windowed, because its own fullscreen mode only draws a small square in the
corner on Wayland.

## Install

This is a normal Omarchy shell plugin (a git repo with `manifest.json` at the
root). Add it, then run `install.sh` once for the command, menu entry, and
app launcher (`omarchy plugin add` never runs install hooks):

```bash
omarchy plugin add https://github.com/shubharthaksangharsha/game-manager --enable
~/.config/omarchy/plugins/game.manager/install.sh
```

Open **Trigger → Games → Game Manager**, or run `game-manager`.

Update later with:

```bash
omarchy plugin update game.manager
~/.config/omarchy/plugins/game.manager/install.sh
omarchy restart shell
```

`./uninstall.sh` removes the launcher and menu entry and leaves your games
where they are. `omarchy plugin remove game.manager` deletes the plugin
checkout.

## Use

**Play** starts the selected game. **Quit** ends it if the game window will
not close. **Windowed** and **Fullscreen** are saved. **Fullscreen** covers
the monitor you are using. The GPU list is the cards in this machine.
Colours follow the current Omarchy theme.

A file marked missing has to be placed next to the exe before Play will
start. **+ Add a Game** scans Downloads for other games.

## Agent API

`game-manager` with no arguments opens the window. Anything else is the API.
Every command prints one JSON object on stdout. `"ok": false` is a failure.
The error text is also on stderr.

```bash
game-manager api tools
game-manager api get
game-manager api scan
game-manager api play '{"id":"matrix-path-of-neo"}'
game-manager api stop '{"id":"matrix-path-of-neo"}'
game-manager api update '{"id":"matrix-path-of-neo","fullscreen":true,"resolution":"1280x768"}'
game-manager api log '{"id":"matrix-path-of-neo"}'
game-manager api add '{"exe":"/path/to/Game.exe","name":"Game"}'
game-manager api remove '{"id":"game"}'
```

A tool call is: run the command, read the JSON, and treat `"ok": false` as a
failure.

## Support

[Buy me a coffee](https://ko-fi.com/devshubh) if this saves you some time.

Bugs, errors, or anything else: open **Contact** on [freepte.devshubh.me](https://freepte.devshubh.me). The message comes straight to me. You can also open an issue on this repo.

## License

MIT. See [LICENSE](LICENSE).
