<p align="center"><img src="docs/icon.svg" width="96" alt="Game Manager icon"></p>

# Game Manager

[![Buy me a coffee](https://img.shields.io/badge/Donate-Buy%20me%20a%20coffee-ff5e5b?logo=kofi&logoColor=white)](https://ko-fi.com/devshubh)

A Steam and Xbox style game launcher for Windows games on
[Omarchy](https://omarchy.org). Browse a store of 4,094 classic PC games,
press **Install**, and play. Game Manager downloads the game, unpacks it into
`~/Games`, finds the exe, adds the DirectX files it needs, and runs it with
Proton. Press **Super + Ctrl + G** at any time, even in the middle of a game,
to bring it up.

![Home](docs/home.jpg)

## What it does

- **Home** shows the game you are playing or played last, with its story,
  screenshots and cover. Your games and a row of store picks sit below it.
- **Library** has every installed game. Click **Fullscreen** to switch to
  windowed, click the resolution to pick another one, and click the GPU to
  switch cards. Only the real GPUs in this machine are listed.
- **Store** lists 4,094 classic Windows games with the cover, size, year,
  genre, About text and screenshots. Search it or filter by genre. These are
  highly compressed editions and carry a **Highly compressed** tag.
- **Install** downloads from MediaFire, resumes if the download stops, unpacks
  zip, 7z, rar and iso files, runs the setup if the game has one, and adds the
  game to the library.
- **Downloads** shows progress and speed, with pause, resume and clear.
- **Check & fix** looks for what stops a game from starting: Steam, Proton,
  the 32-bit graphics driver, the exe, and the DirectX, XInput and audio DLLs
  the game loads. Missing DirectX DLLs are taken from Microsoft's DirectX
  redistributable and placed next to the exe. If a game closes within a few
  seconds of starting, the fix runs on its own and says what it added.
- The look follows the current Omarchy theme.

![Library](docs/library.jpg)

![Store](docs/store.jpg)

![Over a running game](docs/playing.jpg)

## Install

This is an Omarchy shell plugin. Add it, then run `install.sh` once for the
command, the menu entry, the app launcher and the hotkey
(`omarchy plugin add` never runs install hooks):

```bash
omarchy plugin add https://github.com/shubharthaksangharsha/game-manager --enable
~/.config/omarchy/plugins/game.manager/install.sh
```

Open it with **Super + Ctrl + G**, **Trigger → Games → Game Manager**, or
`game-manager`.

### On a fresh Omarchy install

Game Manager needs Steam and Proton to run Windows games. If one of them is
missing, Home shows a banner with a button that sets it up:

- **Set up Steam** runs `omarchy-install-gaming-steam`, which asks for your password.
- **Install Proton** asks Steam to install Proton Experimental.

Old games also need the 32-bit graphics driver for your GPU. If it is
missing, the game's **Check & fix** card has a button that runs
`omarchy-install-gaming-gpu-lib32`.

After that, pick a game in the Store and press **Install**.

### Update

```bash
omarchy plugin update game.manager
~/.config/omarchy/plugins/game.manager/install.sh
omarchy restart shell
```

`./uninstall.sh` removes the command, the menu entry and the launcher. Your
games in `~/Games` stay where they are.

## Where things go

| What | Where |
| --- | --- |
| Games | `~/Games/<Game Name>` |
| Downloads in progress | `~/Games/.downloads` |
| Library and settings | `~/.config/game-manager/library.json` |
| Store catalog and pages | `~/.config/game-manager/` |
| Proton prefixes | `~/.local/share/Steam/steamapps/compatdata/<game>` |

**Uninstall** in a game's page deletes its folder only when it is inside
`~/Games`. **Move to ~/Games** moves games you added from somewhere else.

## Agent API

`game-manager` with no arguments opens the window. Anything else is the API.
Every command prints one JSON object. `"ok": false` is a failure, and the
error text is also on stderr. `game-manager api tools` lists every command
with its arguments.

```bash
game-manager api get
game-manager api play '{"id":"matrix-path-of-neo"}'
game-manager api stop '{"id":"matrix-path-of-neo"}'
game-manager api update '{"id":"matrix-path-of-neo","fullscreen":true,"resolution":"1280x768"}'
game-manager api doctor '{"id":"matrix-path-of-neo","fix":true}'
game-manager api store '{"query":"need for speed","limit":10}'
game-manager api store_game '{"slug":"need-for-speed-most-wanted-n7g"}'
game-manager api install '{"slug":"need-for-speed-most-wanted-n7g"}'
game-manager api cancel '{"slug":"need-for-speed-most-wanted-n7g"}'
game-manager api move '{"id":"game"}'
game-manager api remove '{"id":"game","deleteFiles":true}'
game-manager api setup '{"what":"steam"}'
```

`omarchy-shell shell summon game.manager '{"slug":"<store slug>"}'` opens a
store page, and `'{"id":"<game id>"}'` opens a library game.

## Donate

If Game Manager saves you time, you can
[buy me a coffee on Ko-fi](https://ko-fi.com/devshubh). Found a bug? Open an
issue on this repo.

## License

MIT. See [LICENSE](LICENSE).
