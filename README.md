<p align="center"><img src="docs/icon.svg" width="96" alt="Game Manager icon"></p>

<h1 align="center">Game Manager</h1>

<p align="center">
  A Steam and Xbox style launcher for Windows games on <a href="https://omarchy.org">Omarchy</a>.<br>
  Browse 4,094 classic PC games, press <b>Install</b>, and play.
</p>

<p align="center">
  <a href="https://ko-fi.com/devshubh"><img src="docs/donate.svg" alt="Buy me a coffee on Ko-fi"></a>
</p>

![Home](docs/home.jpg)

Game Manager downloads a game, unpacks it into `~/Games`, finds the exe, adds
the DirectX files it needs, and runs it with Proton. Press **Super + Ctrl + G**
at any time, even in the middle of a game: the game pauses, Game Manager slides
in, and the game resumes when you close it.

## Features

**Home.** The game you are playing or played last, with its story, screenshots
and cover. Your games and a row of store picks sit below it.

**Pause and resume.** Opening Game Manager over a game freezes it and shows a
*Game paused* toast. Closing it resumes the game, puts it back in focus, and
shows *Resumed*. Paused time does not count as playtime. **Resume**, **Quit**
and **Force close** are on Home and in the Library.

![Opened over a running game](docs/paused.jpg)

**Library.** Click **Fullscreen** to switch to windowed, click the resolution
to pick another one, and click the GPU to switch cards. Only the real GPUs in
this machine are listed. Each game shows its developer, publisher, release
year, genre, playtime and screenshots.

**Which screen the game covers.** Fullscreen scales the game over the monitor
that is focused when you press Play. With two monitors, focus the one you want
the game on first. The game stays windowed underneath and Hyprland stretches
that window, because several games draw only a small square in the corner when
their own fullscreen mode is turned on. The resolution setting changes the
picture size only for games that store it in a config file Game Manager
understands. For the others it changes the window size, which is then stretched
over the monitor either way.

![Library](docs/library.jpg)

**Store.** 4,094 classic Windows games with cover, size, year, genre, About
text and screenshots. Search by name (including punctuation-free queries like
`spiderman`), use **AI Search** (Gemini semantic embeddings) to describe what
you want to play, or filter by genre. These are highly compressed editions, so
each one carries a **Highly compressed** tag.

![Store](docs/store.jpg)

**Install.** Downloads from MediaFire or MEGA (with automatic fallback and
resume). Unpacks zip, 7z, rar and iso files, runs the setup if the game has
one, and adds the game to the library with fullscreen enabled by default.
**Downloads** shows progress, speed, pause and resume.

**Check & fix.** Looks for anything that stops a game from starting:
- Steam, Proton and the 32-bit graphics driver;
- the game's exe;
- the DirectX, XInput and audio DLLs the game loads.

Missing DirectX DLLs are taken from Microsoft's DirectX redistributable and
placed next to the exe. If a game closes within a few seconds of starting, the
fix runs on its own and tells you what it added.

**Logs.** Every game has a Log tab with three views: game output, the Proton
log, and an activity log of launches, installs, fixes, pauses and crashes.
There is a *Problems only* filter, and lines are coloured by severity. You can
copy the log or open its folder.

![Logs](docs/logs.jpg)

**Settings.** Open it with the gear or Alt+5. It covers:
- pause on open, and notifications;
- defaults for new games: display, resolution and GPU;
- the Proton version, and whether to fix problems automatically;
- what is installed, with a button to fix anything missing;
- the games folder, and whether to delete downloads after installing;
- the activity log.

![Settings](docs/settings.jpg)

The look follows the current Omarchy theme.

## Install

This is an Omarchy shell plugin. Add it, then run `install.sh` once:

```bash
omarchy plugin add https://github.com/shubharthaksangharsha/game-manager --enable
~/.config/omarchy/plugins/game.manager/install.sh
```

`install.sh` adds three things:
- the `game-manager` command;
- the **Trigger → Games → Game Manager** menu entry;
- the **Super + Ctrl + G** hotkey.

On a fresh Omarchy install it then gets the machine ready to play:

1. **Steam.** If it is missing, the script offers to run
   `omarchy-install-gaming-steam`, which asks for your password.
2. **32-bit graphics drivers.** It checks every GPU and offers to run
   `omarchy-install-gaming-gpu-lib32` if any driver is missing.
3. **Proton.** If it is missing, Steam opens to install Proton Experimental.
   Sign in if asked, then press Install. The script waits until Proton is
   ready; press Enter to skip waiting.

If you skip a step, Game Manager's Settings and Home show what is missing,
with a button to fix it.

### Update

```bash
omarchy plugin update game.manager
~/.config/omarchy/plugins/game.manager/install.sh
omarchy restart shell
```

`./uninstall.sh` removes the command, the menu entry and the hotkey. Your games
in `~/Games` stay where they are.

## Keyboard

| Keys | Action |
| --- | --- |
| Super + Ctrl + G | Open or close Game Manager, and pause or resume the game |
| Type anything / `/` / `Ctrl + F` | Start searching immediately |
| `Tab` / `Shift + Tab` | Cycle focus across search, content, detail panel, and navigation |
| `Ctrl + Tab` / `Alt + 1 … 5` | Switch between Home, Library, Store, Downloads, and Settings |
| Arrow keys / `Enter` | Navigate games, grids, and tabs; play or open selected item |
| Page Up / Page Down | Scroll Home and Settings |
| Esc | Clear search, close screenshot/menu/store page, or dismiss Game Manager |

## Where things go

| What | Where |
| --- | --- |
| Games | `~/Games/<Game Name>` |
| Downloads in progress | `~/Games/.downloads` |
| Library and settings | `~/.config/game-manager/library.json` |
| Activity log | `~/.config/game-manager/activity.log` |
| Game output logs | `~/.config/game-manager/logs/` |
| Proton prefixes | `~/.local/share/Steam/steamapps/compatdata/<game>` |

**Uninstall**, on a game's page, deletes the game's folder only when it is
inside `~/Games`. **Move to ~/Games** moves a game you added from somewhere
else.

## API

`game-manager` with no arguments opens the window. Anything else is the API.
Every command prints one JSON object, and `"ok": false` means it failed. The
error text is also on stderr. `game-manager api tools` lists every command with
its arguments as JSON Schema, so an LLM agent can call them directly.

```bash
# Library and playing
game-manager api get
game-manager api status                       # running games, paused or not, session time
game-manager api play    '{"id":"matrix-path-of-neo"}'
game-manager api pause   '{"id":"matrix-path-of-neo"}'   # no id pauses every running game
game-manager api resume  '{"id":"matrix-path-of-neo"}'
game-manager api stop    '{"id":"matrix-path-of-neo"}'
game-manager api kill    '{"id":"matrix-path-of-neo"}'   # force close, including wineserver
game-manager api restart '{"id":"matrix-path-of-neo"}'
game-manager api update  '{"id":"matrix-path-of-neo","fullscreen":true,"resolution":"1280x768"}'
game-manager api doctor  '{"id":"matrix-path-of-neo","fix":true}'

# Store and installs
game-manager api store      '{"query":"need for speed","limit":10}'
game-manager api store_game '{"slug":"need-for-speed-most-wanted-n7g"}'
game-manager api install    '{"slug":"need-for-speed-most-wanted-n7g"}'
game-manager api cancel     '{"slug":"need-for-speed-most-wanted-n7g"}'

# Logs, settings and setup
game-manager api logs     '{"kind":"activity","lines":50}'
game-manager api logs     '{"kind":"launch","id":"matrix-path-of-neo","errors":true}'
game-manager api settings '{"set":{"pauseOnOpen":true,"defaultResolution":"1280x1024"}}'
game-manager api setup    '{"what":"proton"}'
game-manager api open     '{"what":"games"}'
game-manager api move     '{"id":"game"}'
game-manager api remove   '{"id":"game","deleteFiles":true}'
```

You can also open the window on a specific page:

```bash
omarchy-shell shell summon game.manager '{"view":"settings"}'
omarchy-shell shell summon game.manager '{"id":"matrix-path-of-neo","page":"log"}'
omarchy-shell shell summon game.manager '{"slug":"need-for-speed-most-wanted-n7g"}'
```

## Recent Fixes

- **Nested setup & crack detection (`store.py`):** `find_exe` now detects nested disc/setup directories (`setup/`, `disc/`, `autorun.inf`, `install.zip`, `data1.bin`, `data1.cab`, `setup.exe`) and excludes `crack`/`nocd`/`nodvd` folders from main exe scanning, so installer-based releases run setup and copy crack files automatically instead of launching an uncracked setup binary.
- **Non-blocking window (`GameManager.qml`):** Switched the main launcher from an exclusive `Overlay` `PanelWindow` to a standard `FloatingWindow`, so you can scroll to and interact with other windows (such as your IDE in Hyprland's scrolling layout) without dismissing Game Manager first.
- **Menu cursor flickering (`game_manager.py`):** Changed `ensure_mouse_warp` from `"MouseWarpOverride"="force"` to `"MouseWarpOverride"="enable"` so Wine only warps the pointer for exclusive DirectInput capture instead of snapping the cursor back to center in game menus.
- **Apsara Assistant (`apsara.py`, `GameManager.qml`):** Added an in-app AI Gaming Assistant with a Steam-themed animated `ApsaraRobot`, repo/log RAG retrieval, and scoped Game Manager tools (library, logs, doctor/DLL fixes, display/GPU/WineD3D/mouse-warp settings, play/pause/resume/stop, store search/install, UI navigation — without modifying Game Manager's own source code). Uses **Gemini 4 Hydrogen** (`gemini-4-hydrogen`) by default with a UI model switcher (`4 Hydrogen`, `4 Neon`, `3.8 Flash`, `2.5 Flash`) and **Gemini 4 Live** (`gemini-4-live`, with `gemini-3.1-flash-live-preview` as backup) for real-time voice interaction.
- **Sound system & settings (`game_manager.py`, `GameManager.qml`, `sounds/`):** Added instant `Quickshell.execDetached(["pw-play", ...])` UI sound playback (and `pw-play`/`paplay` in CLI) using the official Steam Deck / Big Picture UI sound system (`play`, `pause`, `resume`, `quit`, `open`, `close`, `nav`, `select`, `tab`, `toggle_on`, `toggle_off`, `toast`) plus synthesized chime fallbacks (`sounds/chime/*.wav`), with a **Sound** section in Settings (enable/disable, Steam vs Chime style, volume 0–100%, per-event toggles, and Test buttons).
- **ApunKaGames Catalog & Automated Installs (`store.py`, `game_manager.py`):** Added 218 ApunKaGames titles (including Prototype 2) with Pixeldrain/MediaFire/MEGA mirror support, silent installer flags, `DOWNLOADED` / `INSTALLING` notifications, and early `installing` library lock so Play stays disabled until setup and doctor finish.
- **Flicker-free Xbox-style overlay (`game_manager.py`, `GameManager.qml`):** Stopped `cmd_pause`/`cmd_resume` from switching monitor resolutions while paused, and automatically switch Game Manager to an `Overlay` `PanelWindow` when a game is running/paused (sliding right over the fullscreen game without flicker) while keeping `FloatingWindow` when no game is running.

## Donate

If Game Manager saves you time, you can
[buy me a coffee on Ko-fi](https://ko-fi.com/devshubh). Found a bug? Open an
issue on this repo.

## License

MIT. See [LICENSE](LICENSE).
