#!/usr/bin/env python3
"""Game Manager: a library of Windows games launched with the installed Proton.

Settings, required files, and the Proton log live next to each game.
Fullscreen and resolution are written into a game config when that game has one.
"""

from __future__ import annotations

import json
import os
import re
import shutil
import signal
import subprocess
import sys
import time
from pathlib import Path

CONFIG_DIR = Path.home() / ".config" / "game-manager"
LIBRARY_PATH = CONFIG_DIR / "library.json"
LOG_DIR = CONFIG_DIR / "logs"

RESOLUTIONS = [
    "640x480",
    "800x600",
    "1024x768",
    "1280x768",
    "1280x1024",
    "1600x1200",
    "1680x1050",
    "1920x1200",
    "1920x1440",
]

# Matrix Path of Neo stores this index in MatrixConfig.INI.
MATRIX_RESOLUTION_INDEX = {
    "640x480": 0,
    "800x600": 1,
    "1024x768": 2,
    "1280x1024": 3,
    "1600x1200": 4,
    "1920x1440": 5,
    "2048x1536": 6,
    "1280x768": 10,
    "1920x1200": 11,
    "1680x1050": 12,
}
MATRIX_INDEX_RESOLUTION = {index: name for name, index in MATRIX_RESOLUTION_INDEX.items()}

INTERESTING_LOG = (
    "err:",
    "Unhandled",
    "page fault",
    "DXVK:",
    "Game:",
    "CRI ERROR",
    "Proton:",
    "fixme:d3dx",
    "OutputDebugString",
    "warn:d3d",
)


def steam_root() -> Path:
    root = Path.home() / ".local" / "share" / "Steam"
    if (root / "steamapps").is_dir():
        return root
    linked = Path.home() / ".steam" / "steam"
    return linked if linked.is_dir() else root


def proton_path() -> Path | None:
    names = ["Proton - Experimental", "Proton - Hotfix"]
    roots = [steam_root() / "steamapps" / "common"]
    for root in roots:
        for name in names:
            path = root / name / "proton"
            if path.is_file():
                return path
        if root.is_dir():
            for child in sorted(root.glob("Proton*")):
                path = child / "proton"
                if path.is_file():
                    return path
    return None


def downloads() -> Path:
    return Path.home() / "Downloads"


def default_library() -> dict:
    home = Path.home()
    matrix = downloads() / "The_Matrix_Path_of_Neo_Win_Files_EN" / "Game Files"
    spider = downloads() / "Ultimate_Spider_Man_Win_Preinstalled_EN" / "Game Files"
    return {
        "games": [
            {
                "id": "matrix-path-of-neo",
                "name": "The Matrix: Path of Neo",
                "exe": str(matrix / "Matrix Path Of Neo.exe"),
                "fullscreen": False,
                "resolution": "1024x768",
                "gpu": "nvidia",
                "dllOverrides": "d3dx9_27=n",
                "config": {"type": "matrix-ini", "path": str(matrix / "MatrixConfig.INI")},
                "files": [
                    {"name": "Matrix Path Of Neo.exe", "required": True, "note": "The game"},
                    {
                        "name": "d3dx9_27.dll",
                        "required": True,
                        "note": "DirectX shader compiler. The game closes at the logo without this file.",
                    },
                    {"name": "EAX.DLL", "required": False, "note": "EAX audio helper shipped with the game"},
                    {"name": "MatrixConfig.INI", "required": True, "note": "Fullscreen and resolution"},
                ],
            },
            {
                "id": "ultimate-spider-man",
                "name": "Ultimate Spider-Man",
                "exe": str(spider / "USM.exe"),
                "fullscreen": False,
                "resolution": "1024x768",
                "gpu": "nvidia",
                "dllOverrides": "d3dx9_24=n",
                "config": {"type": "none"},
                "files": [
                    {"name": "USM.exe", "required": True, "note": "The game"},
                    {"name": "d3dx9_24.dll", "required": True, "note": "DirectX helper shipped beside the exe"},
                    {"name": "binkw32.dll", "required": True, "note": "Video playback"},
                    {"name": "dsound.dll", "required": False, "note": "Audio helper shipped with the game"},
                    {"name": "msvcr71.dll", "required": True, "note": "Visual C++ runtime the game expects"},
                    {"name": "xerces-c_2_3_0.dll", "required": True, "note": "XML library the game loads"},
                ],
            },
        ]
    }


def load_library() -> dict:
    CONFIG_DIR.mkdir(parents=True, exist_ok=True)
    if not LIBRARY_PATH.is_file():
        data = default_library()
        save_library(data)
        return data
    try:
        data = json.loads(LIBRARY_PATH.read_text())
    except (OSError, json.JSONDecodeError):
        data = default_library()
    data.setdefault("games", [])
    return data


def save_library(data: dict) -> None:
    CONFIG_DIR.mkdir(parents=True, exist_ok=True)
    temporary = LIBRARY_PATH.with_suffix(".json.tmp")
    temporary.write_text(json.dumps(data, indent=2) + "\n")
    temporary.replace(LIBRARY_PATH)


def slug(name: str) -> str:
    text = re.sub(r"[^a-z0-9]+", "-", name.lower()).strip("-")
    return text or "game"


def unique_id(library: dict, name: str) -> str:
    base = slug(name)
    taken = {game["id"] for game in library["games"]}
    if base not in taken:
        return base
    number = 2
    while f"{base}-{number}" in taken:
        number += 1
    return f"{base}-{number}"


def find_game(library: dict, game_id: str) -> dict | None:
    for game in library["games"]:
        if game.get("id") == game_id:
            return game
    return None


def ps_lines() -> list[str]:
    try:
        output = subprocess.check_output(["ps", "-eo", "pid=,cmd="], text=True)
    except (OSError, subprocess.CalledProcessError):
        return []
    return output.splitlines()


def pids_matching(needle: str, skip: tuple[str, ...] = ("game_manager.py",)) -> list[int]:
    found = []
    for line in ps_lines():
        if needle not in line:
            continue
        if any(part in line for part in skip):
            continue
        piece = line.strip().split(None, 1)[0]
        if piece.isdigit():
            found.append(int(piece))
    return found


def game_pids(game: dict) -> list[int]:
    exe = Path(game.get("exe") or "")
    if not exe.name:
        return []
    return pids_matching(exe.name)


def is_running(game: dict) -> bool:
    return bool(game_pids(game))


def locate_file(folder: Path, name: str) -> Path | None:
    direct = folder / name
    if direct.is_file():
        return direct
    wanted = name.lower()
    try:
        for child in folder.iterdir():
            if child.is_file() and child.name.lower() == wanted:
                return child
    except OSError:
        return None
    return None


def file_rows(game: dict) -> list[dict]:
    folder = Path(game.get("exe") or "").parent
    rows = []
    for entry in game.get("files") or []:
        name = str(entry.get("name") or "").strip()
        if not name:
            continue
        path = locate_file(folder, name)
        try:
            size = path.stat().st_size if path is not None else 0
        except OSError:
            size = 0
        rows.append(
            {
                "name": name,
                "note": entry.get("note") or "",
                "required": bool(entry.get("required")),
                "ok": path is not None and size > 0,
                "size": size,
                "path": str(path or (folder / name)),
            }
        )
    return rows


def read_matrix_settings(path: Path) -> tuple[bool | None, str | None]:
    try:
        text = path.read_text(errors="replace")
    except OSError:
        return None, None
    fullscreen = re.search(r"^FULLSCREEN\s*=\s*(\d+)", text, re.M)
    resolution = re.search(r"^RESOLUTION\s*=\s*(\d+)", text, re.M)
    full = bool(int(fullscreen.group(1))) if fullscreen else None
    name = None
    if resolution:
        name = MATRIX_INDEX_RESOLUTION.get(int(resolution.group(1)))
    return full, name


def apply_matrix_settings(game: dict) -> str | None:
    config = game.get("config") or {}
    if config.get("type") != "matrix-ini":
        return None
    path = Path(config.get("path") or "")
    if not path.is_file():
        return f"Video config is missing: {path}"
    resolution = game.get("resolution") or "1024x768"
    if resolution not in MATRIX_RESOLUTION_INDEX:
        return f"{resolution} is not a mode this game can store"
    text = path.read_text(errors="replace")
    # The game's own fullscreen mode draws a small square in the corner on
    # Wayland. Keep it windowed and let the launcher scale that window.
    index = MATRIX_RESOLUTION_INDEX[resolution]
    text2, n_full = re.subn(r"^FULLSCREEN\s*=\s*\d+", "FULLSCREEN =0", text, count=1, flags=re.M)
    text3, n_res = re.subn(r"^RESOLUTION\s*=\s*\d+", f"RESOLUTION ={index}", text2, count=1, flags=re.M)
    if n_full == 0 or n_res == 0:
        return "The video config does not have FULLSCREEN and RESOLUTION lines"
    path.write_text(text3)
    return None


def sync_game_from_disk(game: dict) -> None:
    config = game.get("config") or {}
    if config.get("type") != "matrix-ini":
        return
    _full, resolution = read_matrix_settings(Path(config.get("path") or ""))
    if resolution:
        game["resolution"] = resolution


def interesting_lines(path: Path, limit: int = 40) -> list[str]:
    if not path.is_file():
        return []
    try:
        raw = path.read_text(errors="replace").splitlines()
    except OSError:
        return []
    chosen = []
    for line in raw:
        if "OutputDebugString" in line:
            match = re.search(r'OutputDebugStringA? "(.*)"', line)
            text = match.group(1) if match else line
            text = text.replace("\\n", "").strip()
            if text:
                chosen.append(text)
            continue
        if any(token in line for token in INTERESTING_LOG):
            # Drop the wine timestamp prefix when it is present.
            cleaned = re.sub(r"^\d+\.\d+:[0-9a-f:]+:", "", line).strip()
            chosen.append(cleaned or line.strip())
    if not chosen:
        chosen = [line.strip() for line in raw if line.strip() and "trace:" not in line][-limit:]
    return chosen[-limit:]


def public_game(game: dict) -> dict:
    sync_game_from_disk(game)
    exe = Path(game.get("exe") or "")
    proton_log = Path.home() / f"steam-{game['id']}.log"
    launch_log = LOG_DIR / f"{game['id']}.launch.log"
    config = game.get("config") or {"type": "none"}
    if game.get("fullscreen"):
        config_note = "Fullscreen scales the game over the whole monitor. The game stays windowed underneath, so it does not sit in the corner."
    elif config.get("type") == "matrix-ini":
        config_note = "Windowed. Resolution is written into MatrixConfig.INI before launch."
    else:
        config_note = "Saved with the game. This copy has no video config file to write."
    log_lines = interesting_lines(proton_log)
    launch_lines = []
    if launch_log.is_file():
        try:
            launch_lines = [line.strip() for line in launch_log.read_text(errors="replace").splitlines() if line.strip()][-12:]
        except OSError:
            launch_lines = []
    return {
        "id": game["id"],
        "name": game.get("name") or game["id"],
        "exe": str(exe),
        "folder": str(exe.parent),
        "running": is_running(game),
        "fullscreen": bool(game.get("fullscreen")),
        "resolution": game.get("resolution") or "1024x768",
        "resolutions": RESOLUTIONS,
        "gpu": game.get("gpu") or "nvidia",
        "dllOverrides": game.get("dllOverrides") or "",
        "configNote": config_note,
        "files": file_rows(game),
        "log": log_lines,
        "launchLog": launch_lines,
        "protonLog": str(proton_log),
    }


def ok(payload: dict, code: int = 0) -> int:
    payload.setdefault("ok", True)
    print(json.dumps(payload))
    return code


def fail(message: str) -> int:
    print(message, file=sys.stderr)
    print(json.dumps({"ok": False, "error": message}))
    return 1


def cmd_get() -> int:
    library = load_library()
    proton = proton_path()
    games = [public_game(game) for game in library["games"]]
    save_library(library)
    return ok(
        {
            "proton": str(proton) if proton else "",
            "protonReady": proton is not None,
            "resolutions": RESOLUTIONS,
            "games": games,
        }
    )


def cmd_scan() -> int:
    library = load_library()
    known = set()
    for game in library["games"]:
        path = Path(game.get("exe") or "")
        if path.exists():
            known.add(str(path.resolve()))
    skip_dirs = {"crack", "keygen", "ereg", "nodvd", "redist"}
    skip_names = {"setup.exe", "unins000.exe", "unwise.exe", "keygen.exe"}
    found = []
    root = downloads()
    if root.is_dir():
        for dirpath, dirnames, filenames in os.walk(root):
            relative = Path(dirpath).relative_to(root)
            if len(relative.parts) > 4:
                dirnames.clear()
                continue
            dirnames[:] = [
                name for name in dirnames
                if not name.startswith(".") and name.lower() not in skip_dirs
            ]
            for filename in filenames:
                lowered = filename.lower()
                if not lowered.endswith(".exe") or lowered in skip_names or "keygen" in lowered:
                    continue
                path = Path(dirpath) / filename
                try:
                    if path.stat().st_size < 200_000:
                        continue
                    resolved = str(path.resolve())
                except OSError:
                    continue
                if resolved in known:
                    continue
                parent = path.parent
                if parent.name.lower() == "game files":
                    parent = parent.parent
                found.append({"name": parent.name.replace("_", " "), "exe": str(path)})
    found.sort(key=lambda item: item["name"].lower())
    return ok({"found": found})


def fresh_game(name: str, exe: Path, game_id: str) -> dict:
    files = [{"name": exe.name, "required": True, "note": "The game"}]
    overrides = []
    for dll in sorted(exe.parent.glob("d3dx9_*.dll")):
        files.append(
            {
                "name": dll.name,
                "required": True,
                "note": "DirectX helper beside the exe",
            }
        )
        overrides.append(f"{dll.stem}=n")
    config: dict = {"type": "none"}
    ini = exe.parent / "MatrixConfig.INI"
    if ini.is_file():
        config = {"type": "matrix-ini", "path": str(ini)}
        files.append({"name": ini.name, "required": True, "note": "Fullscreen and resolution"})
    return {
        "id": game_id,
        "name": name,
        "exe": str(exe),
        "fullscreen": False,
        "resolution": "1024x768",
        "gpu": "nvidia",
        "dllOverrides": ",".join(overrides),
        "config": config,
        "files": files,
    }


def cmd_add(body: dict) -> int:
    exe = Path(str(body.get("exe") or "")).expanduser()
    if not exe.is_file():
        return fail(f"No game executable at {exe}")
    library = load_library()
    resolved = str(exe.resolve())
    for game in library["games"]:
        existing = Path(game.get("exe") or "")
        if existing.exists() and str(existing.resolve()) == resolved:
            return fail(f"{game.get('name')} is already in the library")
    name = str(body.get("name") or "").strip()
    if not name:
        parent = exe.parent
        if parent.name.lower() == "game files":
            parent = parent.parent
        name = parent.name.replace("_", " ")
    game = fresh_game(name, exe, unique_id(library, name))
    library["games"].append(game)
    save_library(library)
    return ok({"game": public_game(game), "message": f"Added {name}"})


def cmd_remove(body: dict) -> int:
    library = load_library()
    game = find_game(library, str(body.get("id") or ""))
    if game is None:
        return fail("That game is not in the library")
    if is_running(game):
        return fail("Quit the game before removing it")
    library["games"] = [item for item in library["games"] if item["id"] != game["id"]]
    save_library(library)
    return ok({"message": f"Removed {game.get('name')} from the library. The files were left in place."})


def cmd_update(body: dict) -> int:
    library = load_library()
    game = find_game(library, str(body.get("id") or ""))
    if game is None:
        return fail("That game is not in the library")
    if "name" in body and str(body["name"]).strip():
        game["name"] = str(body["name"]).strip()
    if "fullscreen" in body:
        game["fullscreen"] = bool(body["fullscreen"])
    if "resolution" in body:
        resolution = str(body["resolution"])
        if resolution not in RESOLUTIONS:
            return fail(f"{resolution} is not one of the listed modes")
        game["resolution"] = resolution
    if "gpu" in body:
        gpu = str(body["gpu"])
        if gpu not in ("nvidia", "auto"):
            return fail("GPU must be nvidia or auto")
        game["gpu"] = gpu
    if "dllOverrides" in body:
        game["dllOverrides"] = str(body["dllOverrides"]).strip()
    if "files" in body:
        files = []
        for entry in body["files"]:
            name = str(entry.get("name") or "").strip()
            if not name or "/" in name or "\\" in name or name in (".", ".."):
                return fail(f"File name is not usable: {name}")
            files.append(
                {
                    "name": name,
                    "required": bool(entry.get("required", True)),
                    "note": str(entry.get("note") or ""),
                }
            )
        game["files"] = files
    problem = apply_matrix_settings(game)
    save_library(library)
    payload = {"game": public_game(game), "message": "Saved"}
    if problem:
        payload["warning"] = problem
    return ok(payload)


def game_size(game: dict) -> tuple[int, int]:
    match = re.fullmatch(r"(\d+)x(\d+)", str(game.get("resolution") or "1024x768"))
    if not match:
        return 1024, 768
    return int(match.group(1)), int(match.group(2))


def focused_monitor() -> dict | None:
    try:
        monitors = json.loads(subprocess.check_output(["hyprctl", "monitors", "-j"], text=True, timeout=3))
    except (OSError, subprocess.CalledProcessError, json.JSONDecodeError):
        return None
    for monitor in monitors:
        if monitor.get("focused"):
            return monitor
    return monitors[0] if monitors else None


def launch_command(game: dict, proton: Path, exe: Path) -> list[str]:
    command = [str(proton), "run", exe.name]
    if not game.get("fullscreen"):
        return command
    gamescope = shutil.which("gamescope")
    if not gamescope:
        return command
    width, height = game_size(game)
    wrapped = [gamescope, "-f", "-w", str(width), "-h", str(height), "--scaler", "stretch"]
    monitor = focused_monitor()
    if monitor and monitor.get("name"):
        wrapped += ["-O", str(monitor["name"])]
    return wrapped + ["--", *command]


def hypr_dispatch(lua: str) -> None:
    subprocess.run(["hyprctl", "dispatch", lua], check=False, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def cover_window(game: dict) -> None:
    """Scale the game window over the whole monitor.

    The game stays windowed. Hyprland fullscreens the window without asking the
    game to change mode, so the picture is scaled instead of sitting in the corner.
    """
    exe_name = Path(game.get("exe") or "").name
    title_hint = str(game.get("name") or "").lower()
    for _ in range(50):
        time.sleep(0.4)
        pids = set(game_pids(game))
        try:
            clients = json.loads(subprocess.check_output(["hyprctl", "clients", "-j"], text=True, timeout=3))
        except (OSError, subprocess.CalledProcessError, json.JSONDecodeError):
            continue
        for client in clients:
            title = f"{client.get('title') or ''} {client.get('initialTitle') or ''}"
            pid = client.get("pid")
            if pid not in pids and exe_name not in title and title_hint not in title.lower():
                continue
            address = client.get("address")
            if not address:
                continue
            target = f'address:{address}'
            hypr_dispatch(f'hl.dsp.focus({{ window = "{target}" }})')
            # internal 2 = cover the monitor, client 0 = do not tell the game to resize
            hypr_dispatch(
                f'hl.dsp.window.fullscreen_state({{ window = "{target}", internal = 2, client = 0, action = "set" }})'
            )
            return


def launch_env(game: dict) -> dict:
    env = os.environ.copy()
    env["STEAM_COMPAT_CLIENT_INSTALL_PATH"] = str(steam_root())
    env["STEAM_COMPAT_DATA_PATH"] = str(steam_root() / "steamapps" / "compatdata" / game["id"])
    env["SteamGameId"] = game["id"]
    env["SteamAppId"] = "0"
    env["PROTON_LOG"] = "1"
    env["PROTON_LOG_DIR"] = str(Path.home())
    overrides = (game.get("dllOverrides") or "").strip()
    if overrides:
        env["WINEDLLOVERRIDES"] = overrides
    else:
        env.pop("WINEDLLOVERRIDES", None)
    if game.get("gpu") == "nvidia":
        env["DXVK_FILTER_DEVICE_NAME"] = "NVIDIA"
        env["__NV_PRIME_RENDER_OFFLOAD"] = "1"
        env["__GLX_VENDOR_LIBRARY_NAME"] = "nvidia"
        env["__VK_LAYER_NV_optimus"] = "NVIDIA_only"
        icd = "/usr/share/vulkan/icd.d/nvidia_icd.json"
        if Path(icd).is_file():
            env["VK_ICD_FILENAMES"] = icd
    else:
        for key in (
            "DXVK_FILTER_DEVICE_NAME",
            "__NV_PRIME_RENDER_OFFLOAD",
            "__GLX_VENDOR_LIBRARY_NAME",
            "__VK_LAYER_NV_optimus",
            "VK_ICD_FILENAMES",
        ):
            env.pop(key, None)
    return env


def cmd_play(body: dict) -> int:
    library = load_library()
    game = find_game(library, str(body.get("id") or ""))
    if game is None:
        return fail("That game is not in the library")
    if is_running(game):
        return ok({"message": f"{game.get('name')} is already running", "running": True})
    proton = proton_path()
    if proton is None:
        return fail("Proton is not installed in Steam yet")
    exe = Path(game.get("exe") or "")
    if not exe.is_file():
        return fail(f"The executable is missing: {exe}")
    missing = [row["name"] for row in file_rows(game) if row["required"] and not row["ok"]]
    if missing:
        return fail("Missing next to the game: " + ", ".join(missing))
    problem = apply_matrix_settings(game)
    if problem:
        return fail(problem)
    prefix = steam_root() / "steamapps" / "compatdata" / game["id"]
    prefix.mkdir(parents=True, exist_ok=True)
    LOG_DIR.mkdir(parents=True, exist_ok=True)
    launch_log = LOG_DIR / f"{game['id']}.launch.log"
    handle = launch_log.open("ab", buffering=0)
    command = launch_command(game, proton, exe)
    handle.write(f"\n--- launch {time.strftime('%Y-%m-%d %H:%M:%S')} ---\n".encode())
    handle.write((" ".join(command) + "\n").encode())
    try:
        subprocess.Popen(
            command,
            cwd=str(exe.parent),
            env=launch_env(game),
            stdout=handle,
            stderr=subprocess.STDOUT,
            start_new_session=True,
        )
    except OSError as exc:
        return fail(f"Could not start Proton: {exc}")
    if game.get("fullscreen") and not shutil.which("gamescope"):
        import threading
        threading.Thread(target=cover_window, args=(game,), daemon=True).start()
    save_library(library)
    mode = "fullscreen" if game.get("fullscreen") else "a window"
    return ok({"message": f"Starting {game.get('name')} in {mode} at {game.get('resolution')}", "running": True})


def cmd_stop(body: dict) -> int:
    library = load_library()
    game = find_game(library, str(body.get("id") or ""))
    if game is None:
        return fail("That game is not in the library")
    pids = game_pids(game)
    if not pids:
        return ok({"message": f"{game.get('name')} is not running", "running": False})
    for pid in pids:
        try:
            os.kill(pid, signal.SIGTERM)
        except OSError:
            pass
    time.sleep(0.6)
    for pid in game_pids(game):
        try:
            os.kill(pid, signal.SIGKILL)
        except OSError:
            pass
    time.sleep(0.2)
    if not any(is_running(item) for item in library["games"]):
        for pid in pids_matching("/wineserver"):
            try:
                os.kill(pid, signal.SIGTERM)
            except OSError:
                pass
    still = is_running(game)
    if still:
        return fail(f"{game.get('name')} is still running")
    return ok({"message": f"Closed {game.get('name')}", "running": False})


def cmd_log(body: dict) -> int:
    library = load_library()
    game = find_game(library, str(body.get("id") or ""))
    if game is None:
        return fail("That game is not in the library")
    if body.get("clear"):
        for path in (Path.home() / f"steam-{game['id']}.log", LOG_DIR / f"{game['id']}.launch.log"):
            try:
                path.write_text("")
            except OSError:
                pass
        return ok({"message": "Log cleared", "log": [], "launchLog": []})
    shown = public_game(game)
    return ok({"log": shown["log"], "launchLog": shown["launchLog"], "protonLog": shown["protonLog"]})


def cmd_tools() -> int:
    return ok(
        {
            "name": "game-manager",
            "description": "Library of games launched with the Proton already installed by Steam. Fullscreen, resolution, required files, and logs.",
            "tools": [
                {"name": "list", "command": ["game-manager", "api", "get"], "input": {"type": "object"}},
                {"name": "scan", "command": ["game-manager", "api", "scan"], "input": {"type": "object"}},
                {
                    "name": "add",
                    "command": ["game-manager", "api", "add"],
                    "input": {"type": "object", "required": ["exe"], "properties": {"exe": {"type": "string"}, "name": {"type": "string"}}},
                },
                {
                    "name": "update",
                    "command": ["game-manager", "api", "update"],
                    "input": {
                        "type": "object",
                        "required": ["id"],
                        "properties": {
                            "id": {"type": "string"},
                            "fullscreen": {"type": "boolean"},
                            "resolution": {"type": "string"},
                            "gpu": {"type": "string", "enum": ["nvidia", "auto"]},
                            "dllOverrides": {"type": "string"},
                            "files": {"type": "array"},
                        },
                    },
                },
                {"name": "play", "command": ["game-manager", "api", "play"], "input": {"type": "object", "required": ["id"], "properties": {"id": {"type": "string"}}}},
                {"name": "stop", "command": ["game-manager", "api", "stop"], "input": {"type": "object", "required": ["id"], "properties": {"id": {"type": "string"}}}},
                {"name": "log", "command": ["game-manager", "api", "log"], "input": {"type": "object", "required": ["id"], "properties": {"id": {"type": "string"}, "clear": {"type": "boolean"}}}},
                {"name": "remove", "command": ["game-manager", "api", "remove"], "input": {"type": "object", "required": ["id"], "properties": {"id": {"type": "string"}}}},
            ],
        }
    )


COMMANDS = {
    "tools": lambda body: cmd_tools(),
    "get": lambda body: cmd_get(),
    "scan": lambda body: cmd_scan(),
    "add": cmd_add,
    "remove": cmd_remove,
    "update": cmd_update,
    "play": cmd_play,
    "stop": cmd_stop,
    "log": cmd_log,
}


def main(argv: list[str]) -> int:
    if len(argv) < 2 or argv[0] != "api" or argv[1] not in COMMANDS:
        return fail("Use: game-manager api get|scan|add|update|play|stop|remove|log|tools")
    body: dict = {}
    if len(argv) > 2 and argv[2]:
        try:
            body = json.loads(argv[2])
        except json.JSONDecodeError as exc:
            return fail(f"The JSON argument could not be read: {exc}")
        if not isinstance(body, dict):
            return fail("The JSON argument must be an object")
    return COMMANDS[argv[1]](body)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
