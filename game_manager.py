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
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

CONFIG_DIR = Path.home() / ".config" / "game-manager"
LIBRARY_PATH = CONFIG_DIR / "library.json"
LOG_DIR = CONFIG_DIR / "logs"
COVER_DIR = CONFIG_DIR / "covers"
GEMINI_ENV = Path.home() / ".config" / "facecam-lock" / "guard.env"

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


PCI_VENDOR = {"10de": "nvidia", "8086": "intel", "1002": "amd"}
_GPU_CACHE: list[dict] | None = None


def _lspci_names() -> dict[str, str]:
    names: dict[str, str] = {}
    try:
        output = subprocess.check_output(["lspci", "-mm", "-D"], text=True, timeout=3)
    except (OSError, subprocess.CalledProcessError):
        return names
    for line in output.splitlines():
        parts = re.findall(r'"[^"]*"|\S+', line)
        if len(parts) < 4:
            continue
        kind = parts[1].strip('"')
        if "VGA" not in kind and "3D" not in kind and "Display" not in kind:
            continue
        device = parts[3].strip('"')
        bracket = re.search(r"\[([^\]]+)]", device)
        names[parts[0]] = bracket.group(1) if bracket else device
    return names


def _nvidia_product() -> str:
    try:
        output = subprocess.check_output(["nvidia-smi", "-L"], text=True, timeout=3)
    except (OSError, subprocess.CalledProcessError):
        return ""
    match = re.search(r"GPU \d+: (.+?) \(UUID", output)
    if not match:
        return ""
    name = re.sub(r"^NVIDIA\s+", "", match.group(1))
    name = re.sub(r"^GeForce\s+", "", name)
    return re.sub(r"\s+GPU$", "", name).strip()


def available_gpus() -> list[dict]:
    global _GPU_CACHE
    if _GPU_CACHE is not None:
        return _GPU_CACHE
    labels = _lspci_names()
    nvidia_name = _nvidia_product()
    found: list[dict] = []
    seen: set[str] = set()
    drm = Path("/sys/class/drm")
    cards = sorted(path for path in drm.glob("card[0-9]") if (path / "device" / "vendor").is_file())
    for card in cards:
        device = card / "device"
        try:
            vendor = device.joinpath("vendor").read_text().strip().lower().removeprefix("0x")
            slot = device.joinpath("uevent").read_text(errors="replace")
        except OSError:
            continue
        kind = PCI_VENDOR.get(vendor)
        if not kind or kind in seen:
            continue
        slot_name = ""
        slot_match = re.search(r"PCI_SLOT_NAME=(\S+)", slot)
        if slot_match:
            slot_name = slot_match.group(1)
        label = nvidia_name if kind == "nvidia" and nvidia_name else labels.get(slot_name, "")
        label = label.replace(" Graphics", "").replace(" Mobile / Max-Q", "").strip()
        if not label:
            label = {"nvidia": "NVIDIA", "intel": "Intel", "amd": "AMD"}[kind]
        seen.add(kind)
        found.append({"id": kind, "name": label})
    found.sort(key=lambda gpu: 0 if gpu["id"] in ("nvidia", "amd") else 1)
    _GPU_CACHE = found
    return found


def resolve_gpu(stored: str | None) -> str:
    gpus = available_gpus()
    ids = [gpu["id"] for gpu in gpus]
    if stored in ids:
        return str(stored)
    for gpu in gpus:
        if gpu["id"] in ("nvidia", "amd"):
            return gpu["id"]
    return ids[0] if ids else ""


def gemini_keys() -> list[str]:
    keys: list[str] = []

    def add(raw: str) -> None:
        for part in raw.replace(";", ",").split(","):
            part = part.strip().strip("'\"")
            if part and part not in keys:
                keys.append(part)

    for name in ("GEMINI_API_KEYS", "GEMINI_API_KEY"):
        add(os.environ.get(name, ""))
    try:
        for line in GEMINI_ENV.read_text().splitlines():
            line = line.strip()
            if not line or line.startswith("#") or "=" not in line:
                continue
            name, _, value = line.partition("=")
            if name.strip() in ("GEMINI_API_KEYS", "GEMINI_API_KEY"):
                add(value)
    except OSError:
        pass
    return keys


def gemini_title(name: str) -> str | None:
    """Ask Gemini which game this library name is, so the cover search is exact."""
    keys = gemini_keys()
    if not keys:
        return None
    prompt = (
        "Identify this Windows game. Reply with only its English Wikipedia page title. "
        "Prefer the video-game article when a film shares the name. "
        "Examples: The Matrix: Path of Neo, Ultimate Spider-Man (video game). "
        f"Local name: {name}"
    )
    body = json.dumps(
        {
            "contents": [{"parts": [{"text": prompt}]}],
            "generationConfig": {"temperature": 0, "maxOutputTokens": 40},
        }
    ).encode()
    for model in ("gemini-2.5-flash-lite", "gemini-2.0-flash", "gemini-2.5-flash"):
        request = urllib.request.Request(
            f"https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent?key={keys[0]}",
            data=body,
            headers={"Content-Type": "application/json"},
        )
        try:
            with urllib.request.urlopen(request, timeout=12) as response:
                payload = json.load(response)
            text = payload["candidates"][0]["content"]["parts"][0]["text"]
        except (OSError, urllib.error.URLError, json.JSONDecodeError, KeyError, IndexError, TypeError, TimeoutError):
            continue
        title = str(text).strip().strip('"').splitlines()[0].strip()
        if title:
            return title[:120]
    return None


def _wiki_get(url: str) -> dict | list | None:
    request = urllib.request.Request(url, headers={"User-Agent": "game-manager/1.0 (personal library)"})
    try:
        with urllib.request.urlopen(request, timeout=12) as response:
            return json.load(response)
    except (OSError, urllib.error.URLError, json.JSONDecodeError, TimeoutError):
        return None


def wiki_image(title: str) -> str | None:
    slug = urllib.parse.quote(title.replace(" ", "_"), safe="")
    payload = _wiki_get(f"https://en.wikipedia.org/api/rest_v1/page/summary/{slug}")
    if not isinstance(payload, dict):
        return None
    image = payload.get("originalimage") or payload.get("thumbnail") or {}
    source = image.get("source") if isinstance(image, dict) else ""
    return str(source) if source else None


def wiki_search_image(query: str) -> str | None:
    url = "https://en.wikipedia.org/w/api.php?" + urllib.parse.urlencode(
        {"action": "opensearch", "search": f"{query} video game", "limit": "4", "namespace": "0", "format": "json"}
    )
    payload = _wiki_get(url)
    titles = payload[1] if isinstance(payload, list) and len(payload) > 1 else []
    for title in titles:
        image = wiki_image(str(title))
        if image:
            return image
    return None


def cover_path(game_id: str) -> Path:
    return COVER_DIR / f"{game_id}.jpg"


def fetch_cover(game: dict) -> Path | None:
    destination = cover_path(game["id"])
    if destination.is_file() and destination.stat().st_size > 1000:
        return destination
    name = str(game.get("name") or game["id"])
    title = gemini_title(name)
    image = wiki_image(title) if title else None
    if not image:
        image = wiki_search_image(title or name)
    if not image:
        return None
    request = urllib.request.Request(image, headers={"User-Agent": "game-manager/1.0 (personal library)"})
    try:
        with urllib.request.urlopen(request, timeout=20) as response:
            data = response.read()
    except (OSError, urllib.error.URLError, TimeoutError):
        return None
    if len(data) < 1000:
        return None
    COVER_DIR.mkdir(parents=True, exist_ok=True)
    temporary = destination.with_suffix(".part")
    temporary.write_bytes(data)
    temporary.replace(destination)
    return destination


def fetch_missing_covers() -> None:
    for game in load_library().get("games") or []:
        if not cover_path(game["id"]).is_file():
            fetch_cover(game)


def queue_covers() -> None:
    missing = [game for game in load_library().get("games") or [] if not cover_path(game["id"]).is_file()]
    if not missing:
        return
    subprocess.Popen(
        [sys.executable, str(Path(__file__).resolve()), "--covers"],
        start_new_session=True,
        stdin=subprocess.DEVNULL,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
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
        "gpu": resolve_gpu(game.get("gpu")),
        "cover": str(cover_path(game["id"])) if cover_path(game["id"]).is_file() else "",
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
    queue_covers()
    return ok(
        {
            "proton": str(proton) if proton else "",
            "protonReady": proton is not None,
            "resolutions": RESOLUTIONS,
            "gpus": available_gpus(),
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
        "gpu": resolve_gpu("nvidia"),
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
        choices = {item["id"] for item in available_gpus()}
        if gpu not in choices:
            return fail("That GPU is not on this machine")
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


def cover_note(game: dict, text: str) -> None:
    launch_log = LOG_DIR / f"{game['id']}.launch.log"
    try:
        with launch_log.open("a") as handle:
            handle.write(text + "\n")
    except OSError:
        pass


def window_matches(client: dict, exe_name: str, title_hint: str, pids: set[int]) -> bool:
    title = f"{client.get('title') or ''} {client.get('initialTitle') or ''}"
    pid = client.get("pid")
    if isinstance(pid, int) and pid in pids:
        return True
    if exe_name and exe_name in title:
        return True
    return bool(title_hint and title_hint in title.lower())


def cover_window(game: dict) -> None:
    """Scale the game window over the monitor the user is looking at.

    The game stays windowed underneath. Hyprland covers the monitor without
    telling the game to switch into its own fullscreen mode, which is what
    left the picture as a small square in the corner.
    """
    exe_name = Path(game.get("exe") or "").name
    title_hint = str(game.get("name") or "").lower()
    deadline = time.time() + 25
    announced = False
    while time.time() < deadline:
        time.sleep(0.4)
        pids = set(game_pids(game))
        try:
            clients = json.loads(subprocess.check_output(["hyprctl", "clients", "-j"], text=True, timeout=3))
            monitors = json.loads(subprocess.check_output(["hyprctl", "monitors", "-j"], text=True, timeout=3))
        except (OSError, subprocess.CalledProcessError, json.JSONDecodeError):
            continue
        client = next((item for item in clients if window_matches(item, exe_name, title_hint, pids)), None)
        address = (client or {}).get("address")
        if not address:
            continue
        monitor = next((item for item in monitors if item.get("focused")), None)
        if monitor is None and monitors:
            monitor = monitors[0]
        target = f"address:{address}"
        hypr_dispatch(f'hl.dsp.window.float({{ window = "{target}", action = "set" }})')
        if monitor and monitor.get("name"):
            hypr_dispatch(f'hl.dsp.window.move({{ window = "{target}", monitor = "{monitor["name"]}" }})')
        hypr_dispatch(f'hl.dsp.focus({{ window = "{target}" }})')
        # internal 2 covers the monitor. client 0 leaves the game windowed.
        hypr_dispatch(
            'hl.dsp.window.fullscreen_state({ window = "'
            + target
            + '", internal = 2, client = 0, action = "set", layout_aware = false })'
        )
        if not announced:
            name = monitor.get("name") if monitor else "the focused monitor"
            cover_note(game, f"Fullscreen is scaling the game over {name}.")
            announced = True
    if not announced:
        cover_note(game, "Fullscreen could not find the game window.")


def start_cover(game: dict) -> None:
    """Run the scaler in its own process.

    A thread inside this command dies as soon as the command returns, which
    is before Proton has opened the game window.
    """
    subprocess.Popen(
        [sys.executable, str(Path(__file__).resolve()), "--cover", game["id"]],
        start_new_session=True,
        stdin=subprocess.DEVNULL,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )


def launch_env(game: dict) -> dict:
    env = os.environ.copy()
    env["STEAM_COMPAT_CLIENT_INSTALL_PATH"] = str(steam_root())
    env["STEAM_COMPAT_DATA_PATH"] = str(steam_root() / "steamapps" / "compatdata" / game["id"])
    env["SteamGameId"] = game["id"]
    env["SteamAppId"] = "0"
    # Proton's log turns on a wine trace that has crashed this game mid-load.
    env.pop("PROTON_LOG", None)
    env.pop("PROTON_LOG_DIR", None)
    env.pop("WINEDEBUG", None)
    overrides = (game.get("dllOverrides") or "").strip()
    if overrides:
        env["WINEDLLOVERRIDES"] = overrides
    else:
        env.pop("WINEDLLOVERRIDES", None)
    for key in (
        "DXVK_FILTER_DEVICE_NAME",
        "__NV_PRIME_RENDER_OFFLOAD",
        "__GLX_VENDOR_LIBRARY_NAME",
        "__VK_LAYER_NV_optimus",
        "VK_ICD_FILENAMES",
    ):
        env.pop(key, None)
    gpu = resolve_gpu(game.get("gpu"))
    if gpu == "nvidia":
        env["DXVK_FILTER_DEVICE_NAME"] = "NVIDIA"
        env["__NV_PRIME_RENDER_OFFLOAD"] = "1"
        env["__GLX_VENDOR_LIBRARY_NAME"] = "nvidia"
        env["__VK_LAYER_NV_optimus"] = "NVIDIA_only"
        icd = "/usr/share/vulkan/icd.d/nvidia_icd.json"
    elif gpu == "intel":
        env["DXVK_FILTER_DEVICE_NAME"] = "Intel"
        icd = "/usr/share/vulkan/icd.d/intel_icd.json"
    elif gpu == "amd":
        env["DXVK_FILTER_DEVICE_NAME"] = "AMD"
        icd = "/usr/share/vulkan/icd.d/radeon_icd.json"
    else:
        icd = ""
    if icd and Path(icd).is_file():
        env["VK_ICD_FILENAMES"] = icd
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
        start_cover(game)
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
                            "gpu": {"type": "string", "enum": [item["id"] for item in available_gpus()]},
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
    if argv and argv[0] == "--covers":
        fetch_missing_covers()
        return 0
    if argv and argv[0] == "--cover" and len(argv) > 1:
        game = find_game(load_library(), argv[1])
        if game is not None and game.get("fullscreen"):
            cover_window(game)
        return 0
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
