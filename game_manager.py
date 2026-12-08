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


# urllib and concurrent.futures are only needed by download/sync code paths. Loading them
# costs ~50 ms of CPU, so the status poll (every few seconds) imports them lazily through
# these proxies; attribute access behaves exactly like the real modules.
import importlib as _importlib


class _LazyModule:
    __slots__ = ("_lazy_name",)

    def __init__(self, name: str) -> None:
        object.__setattr__(self, "_lazy_name", name)

    def _lazy_load(self):
        return _importlib.import_module(object.__getattribute__(self, "_lazy_name"))

    def __getattr__(self, attr: str):
        return getattr(self._lazy_load(), attr)


class _LazyUrllib:
    request = _LazyModule("urllib.request")
    error = _LazyModule("urllib.error")
    parse = _LazyModule("urllib.parse")


urllib = _LazyUrllib()

# A __pycache__ folder inside the plugin directory makes the shell reload the plugin.
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
import store  # noqa: E402

CONFIG_DIR = Path.home() / ".config" / "game-manager"
LIBRARY_PATH = CONFIG_DIR / "library.json"
LOG_DIR = CONFIG_DIR / "logs"
ACTIVITY_PATH = CONFIG_DIR / "activity.log"
MONITOR_STATE_PATH = CONFIG_DIR / "monitor_state.json"
DEFAULT_SETTINGS = {
    "pauseOnOpen": True,
    "autoFix": True,
    "deleteArchives": True,
    "notifications": True,
    "soundEnabled": True,
    "soundPack": "steam",
    "soundVolume": 80,
    "soundPlay": True,
    "soundPause": True,
    "soundResume": True,
    "soundQuit": True,
    "soundOpen": True,
    "soundClose": True,
    "soundNav": True,
    "soundTrigger": True,
    "defaultFullscreen": True,
    "defaultResolution": "1024x768",
    "defaultGpu": "auto",
    "defaultMonitor": "kogan",
    "lockMouse": True,
    "proton": "auto",
}
SOUND_DIR = Path(__file__).resolve().parent / "sounds"
USER_SOUND_DIR = CONFIG_DIR / "sounds"
ERROR_LINE = re.compile(r"err|fail|crash|exception|missing|not found|unhandled|warn|closed after", re.I)
HARMLESS_LINE = re.compile(r"nvngx_update\.exe|fsync: up and running|esync: up and running", re.I)
COVER_DIR = CONFIG_DIR / "covers"
GAMES_DIR = store.GAMES_DIR
GEMINI_ENV = Path.home() / ".config" / "facecam-lock" / "guard.env"
PROTON_APP_ID = "1493710"
LIB32_DRIVER = {
    "nvidia": "/usr/lib32/libGLX_nvidia.so.0",
    "intel": "/usr/lib32/libvulkan_intel.so",
    "amd": "/usr/lib32/libvulkan_radeon.so",
}

RESOLUTIONS = [
    "640x480",
    "800x600",
    "1024x768",
    "1280x720",
    "1280x768",
    "1280x1024",
    "1600x1200",
    "1680x1050",
    "1920x1080",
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
    for env_path in (
        CONFIG_DIR / "gemini.env",
        GEMINI_ENV,
        Path.home() / "apsara-dark" / "backend" / ".env",
        Path.home() / "apsara-dark" / "local.properties",
    ):
        try:
            for line in env_path.read_text().splitlines():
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
    for suffix in (".jpg", ".webp", ".png"):
        path = COVER_DIR / f"{game_id}{suffix}"
        if path.is_file() and path.stat().st_size > 1000:
            return path
    return COVER_DIR / f"{game_id}.jpg"


def save_cover(game_id: str, url: str) -> Path | None:
    if not url:
        return None
    suffix = Path(urllib.parse.urlparse(url).path).suffix.lower() or ".jpg"
    if suffix not in (".jpg", ".jpeg", ".webp", ".png"):
        suffix = ".jpg"
    try:
        data, _ = store.fetch(url, timeout=20)
    except (OSError, urllib.error.URLError, TimeoutError, ValueError):
        return None
    if len(data) < 1000:
        return None
    COVER_DIR.mkdir(parents=True, exist_ok=True)
    destination = COVER_DIR / f"{game_id}{suffix}"
    temporary = destination.with_suffix(".part")
    temporary.write_bytes(data)
    temporary.replace(destination)
    return destination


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


def needs_metadata(game: dict) -> bool:
    if not cover_path(game["id"]).is_file():
        return True
    slug = game.get("store")
    if slug:
        return store.cached_detail(slug) is None
    return time.time() - float(game.get("storeChecked") or 0) > 7 * 86400


def fetch_metadata() -> None:
    """Find each library game in the store for its cover, About text, and screenshots."""
    for game in load_library().get("games") or []:
        if not needs_metadata(game):
            continue
        slug = game.get("store")
        if not slug:
            entry = store.search_title(str(game.get("name") or ""))
            library = load_library()
            stored = find_game(library, game["id"])
            if stored is None:
                continue
            stored["storeChecked"] = time.time()
            if entry:
                stored["store"] = slug = entry["slug"]
            save_library(library)
        detail = None
        if slug:
            try:
                detail = store.game_detail(slug)
            except (OSError, urllib.error.URLError, TimeoutError, ValueError):
                detail = None
        if not cover_path(game["id"]).is_file():
            entry = store.catalog_entry(slug) if slug else None
            url = (detail or {}).get("cover") or (entry or {}).get("cover") or ""
            if not save_cover(game["id"], url):
                fetch_cover(game)


def queue_covers() -> None:
    missing = [game for game in load_library().get("games") or [] if needs_metadata(game)]
    if not missing:
        return
    marker = CONFIG_DIR / ".metadata-running"
    try:
        if marker.is_file() and time.time() - marker.stat().st_mtime < 120:
            return
        marker.parent.mkdir(parents=True, exist_ok=True)
        marker.write_text(str(time.time()))
    except OSError:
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


def proton_versions() -> list[dict]:
    found = []
    for root in (steam_root() / "steamapps" / "common", steam_root() / "compatibilitytools.d"):
        if root.is_dir():
            for child in sorted(root.iterdir()):
                if (child / "proton").is_file():
                    found.append({"name": child.name, "path": str(child / "proton")})
    return found


def proton_path() -> Path | None:
    wanted = settings().get("proton") or "auto"
    if wanted != "auto":
        for version in proton_versions():
            if version["name"] == wanted:
                return Path(version["path"])
    names = ["Proton - Experimental", "Proton - Hotfix"]
    roots = [steam_root() / "steamapps" / "common", steam_root() / "compatibilitytools.d"]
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


def folder_name(title: str) -> str:
    text = title.replace(":", " -").replace("/", "-")
    text = re.sub(r'[<>"\\|?*]', "", text)
    return re.sub(r"\s+", " ", text).strip(" .") or "Game"


def default_library() -> dict:
    matrix = GAMES_DIR / "The Matrix - Path of Neo" / "Game Files"
    spider = GAMES_DIR / "Ultimate Spider-Man" / "Game Files"
    if not matrix.is_dir():
        matrix = downloads() / "The_Matrix_Path_of_Neo_Win_Files_EN" / "Game Files"
    if not spider.is_dir():
        spider = downloads() / "Ultimate_Spider_Man_Win_Preinstalled_EN" / "Game Files"
    library = {
        "games": [
            {
                "id": "matrix-path-of-neo",
                "name": "The Matrix: Path of Neo",
                "exe": str(matrix / "Matrix Path Of Neo.exe"),
                "fullscreen": True,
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
                "fullscreen": True,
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
    known = {"matrix-path-of-neo": matrix, "ultimate-spider-man": spider}
    library["games"] = [game for game in library["games"] if known[game["id"]].is_dir()]
    return library


def load_library() -> dict:
    CONFIG_DIR.mkdir(parents=True, exist_ok=True)
    if not LIBRARY_PATH.is_file():
        data = default_library()
        save_library(data)
        return data
    for attempt in range(5):
        try:
            data = json.loads(LIBRARY_PATH.read_text())
            break
        except (OSError, json.JSONDecodeError):
            if attempt == 4:
                raise RuntimeError(f"{LIBRARY_PATH} is damaged. Fix or delete it, then reopen Game Manager.")
            time.sleep(0.1)
    data.setdefault("games", [])
    return data


def save_library(data: dict) -> None:
    CONFIG_DIR.mkdir(parents=True, exist_ok=True)
    temporary = LIBRARY_PATH.with_suffix(f".json.{os.getpid()}.tmp")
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


def settings(library: dict | None = None) -> dict:
    stored = (library if library is not None else load_library()).get("settings") or {}
    merged = dict(DEFAULT_SETTINGS)
    merged.update({key: value for key, value in stored.items() if key in DEFAULT_SETTINGS})
    return merged


def log_event(kind: str, message: str, game_id: str = "", level: str = "info") -> None:
    """One line per thing that happened, read by the Activity log and `api logs`."""
    row = {"t": time.time(), "kind": kind, "game": game_id, "level": level, "message": message}
    try:
        CONFIG_DIR.mkdir(parents=True, exist_ok=True)
        with ACTIVITY_PATH.open("a") as handle:
            handle.write(json.dumps(row) + "\n")
        if ACTIVITY_PATH.stat().st_size > 1_000_000:
            lines = ACTIVITY_PATH.read_text().splitlines()[-2000:]
            ACTIVITY_PATH.write_text("\n".join(lines) + "\n")
    except OSError:
        pass


def read_activity(game_id: str = "", limit: int = 200) -> list[dict]:
    try:
        lines = ACTIVITY_PATH.read_text().splitlines()
    except OSError:
        return []
    rows = []
    for line in reversed(lines):
        try:
            row = json.loads(line)
        except json.JSONDecodeError:
            continue
        if game_id and row.get("game") != game_id:
            continue
        rows.append(row)
        if len(rows) >= limit:
            break
    rows.reverse()
    return rows


def shell_toast(tag: str, title: str, text: str, glyph: str = "\uf11b", cover: str = "", urgent: bool = False) -> bool:
    omarchy_shell = shutil.which("omarchy-shell")
    if not omarchy_shell:
        return False
    payload = json.dumps(
        {
            "tag": tag,
            "title": title,
            "text": text,
            "glyph": glyph,
            "cover": cover,
            "urgent": urgent,
        }
    )
    try:
        res = subprocess.run(
            [omarchy_shell, "-q", "shell", "call", "game.manager", "toast", payload],
            check=False,
            timeout=2,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
        return res.returncode == 0
    except (OSError, subprocess.SubprocessError):
        return False


def notify(
    title: str,
    body: str,
    urgent: bool = False,
    tag: str = "",
    glyph: str = "\uf11b",
    cover: str = "",
) -> None:
    if not settings().get("notifications"):
        return
    if shell_toast(tag or ("ALERT" if urgent else "GAME MANAGER"), title, body, glyph=glyph, cover=cover, urgent=urgent):
        return
    if not shutil.which("notify-send"):
        return
    command = ["notify-send", "-a", "Game Manager", "-i", str(Path(__file__).resolve().parent / "docs" / "icon.svg")]
    if urgent:
        command += ["-u", "critical"]
    subprocess.run(command + [title, body], check=False, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def find_game(library: dict, game_id: str) -> dict | None:
    for game in library["games"]:
        if game.get("id") == game_id:
            return game
    return None


_PS_CACHE: tuple[float, list[str]] = (0.0, [])


def ps_lines() -> list[str]:
    global _PS_CACHE
    if time.monotonic() - _PS_CACHE[0] < 0.15:
        return _PS_CACHE[1]
    try:
        output = subprocess.check_output(["ps", "-eo", "pid=,cmd="], text=True)
    except (OSError, subprocess.CalledProcessError):
        return []
    _PS_CACHE = (time.monotonic(), output.splitlines())
    return _PS_CACHE[1]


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


def game_paused(game: dict) -> bool:
    for pid in game_pids(game):
        try:
            stat = Path(f"/proc/{pid}/stat").read_text()
        except OSError:
            continue
        if stat[stat.rfind(")") + 2:].startswith("T"):
            return True
    return False


def signal_game(game: dict, sig: int) -> int:
    sent = 0
    for pid in game_pids(game):
        try:
            os.kill(pid, sig)
            sent += 1
        except OSError:
            pass
    return sent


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


def ini_resolution(game: dict) -> str | None:
    """Read resolution from known per-game ini files next to the executable."""
    exe = Path(game.get("exe") or "")
    folder = exe.parent
    if not folder.is_dir():
        return None
    freedom_ini = folder / "Freedom.ini"
    if freedom_ini.is_file():
        match = re.search(r"^Resolution\s+(\d+x\d+)\b", freedom_ini.read_text(errors="replace"), re.M)
        if match:
            return match.group(1)
    dwarves_ini = folder / "Dwarves.ini"
    if dwarves_ini.is_file():
        text = dwarves_ini.read_text(errors="replace")
        dx = re.search(r"^ScreenDX\s*=\s*(\d+)", text, re.M)
        dy = re.search(r"^ScreenDY\s*=\s*(\d+)", text, re.M)
        if dx and dy:
            return f"{dx.group(1)}x{dy.group(1)}"
    return None


def apply_ini_resolution(game: dict) -> None:
    """Write an explicitly chosen resolution back to Freedom.ini / Dwarves.ini when present."""
    resolution = str(game.get("resolution") or "")
    match = re.fullmatch(r"(\d+)x(\d+)", resolution)
    exe = Path(game.get("exe") or "")
    if not match or not exe.parent.is_dir():
        return
    freedom_ini = exe.parent / "Freedom.ini"
    if freedom_ini.is_file():
        text = freedom_ini.read_text(errors="replace")
        updated, count = re.subn(r"^(Resolution\s+)\d+x\d+\b", rf"\g<1>{resolution}", text, count=1, flags=re.M)
        if count and updated != text:
            freedom_ini.write_text(updated)
    dwarves_ini = exe.parent / "Dwarves.ini"
    if dwarves_ini.is_file():
        text = dwarves_ini.read_text(errors="replace")
        updated, count_x = re.subn(r"^(ScreenDX\s*=\s*)\d+", rf"\g<1>{match.group(1)}", text, count=1, flags=re.M)
        updated, count_y = re.subn(r"^(ScreenDY\s*=\s*)\d+", rf"\g<1>{match.group(2)}", updated, count=1, flags=re.M)
        if (count_x or count_y) and updated != text:
            dwarves_ini.write_text(updated)
    user_reg = steam_root() / "steamapps" / "compatdata" / game["id"] / "pfx" / "user.reg"
    if user_reg.is_file():
        text = user_reg.read_text(errors="replace")
        updated, count = re.subn(
            r'(\[Software\\\\Activision\\\\[^\]\r\n]+\\\\Settings\][^\[]*?"Resolution"=)"\d+x\d+"',
            rf'\g<1>"{resolution}"',
            text,
            count=1,
            flags=re.S,
        )
        if count and updated != text:
            user_reg.write_text(updated)


def sync_game_from_disk(game: dict) -> None:
    config = game.get("config") or {}
    if config.get("type") == "matrix-ini":
        _full, resolution = read_matrix_settings(Path(config.get("path") or ""))
        if resolution:
            game["resolution"] = resolution
        return
    detected = ini_resolution(game)
    if detected:
        game["resolution"] = detected


def interesting_lines(path: Path, limit: int = 40) -> list[str]:
    if not path.is_file():
        return []
    try:
        # Proton logs reach tens of MB; the last 256 KB holds what matters and keeps `get` fast.
        with path.open("rb") as handle:
            handle.seek(max(0, path.stat().st_size - 262144))
            raw = handle.read().decode(errors="replace").splitlines()
    except OSError:
        return []
    wanted = re.compile("|".join(re.escape(token) for token in INTERESTING_LOG))
    chosen = []
    for line in raw:
        if "OutputDebugString" in line:
            match = re.search(r'OutputDebugStringA? "(.*)"', line)
            text = match.group(1) if match else line
            text = text.replace("\\n", "").strip()
            if text:
                chosen.append(text)
            continue
        if wanted.search(line):
            # Drop the wine timestamp prefix when it is present.
            cleaned = re.sub(r"^\d+\.\d+:[0-9a-f:]+:", "", line).strip()
            chosen.append(cleaned or line.strip())
    if not chosen:
        chosen = [line.strip() for line in raw if line.strip() and "trace:" not in line][-limit:]
    return chosen[-limit:]


def install_root(game: dict) -> Path:
    """The top folder that holds the whole game, not just the folder with the exe."""
    if game.get("installDir"):
        return Path(game["installDir"])
    exe = Path(game.get("exe") or "")
    for base in (downloads(), GAMES_DIR):
        try:
            relative = exe.relative_to(base)
        except ValueError:
            continue
        if len(relative.parts) > 1:
            return base / relative.parts[0]
    parent = exe.parent
    return parent.parent if parent.name.lower() == "game files" else parent


def in_games_dir(game: dict) -> bool:
    try:
        install_root(game).relative_to(GAMES_DIR)
    except ValueError:
        return False
    return True


def is_installing(game: dict) -> bool:
    if game.get("installing"):
        return True
    slug = str(game.get("store") or "")
    gid = str(game.get("id") or "")
    for job in store.load_jobs():
        if job.get("state") in store.ACTIVE_JOB_STATES and (
            (slug and job.get("slug") == slug) or (gid and job.get("gameId") == gid)
        ):
            return True
    return False


def _source_info(slug: str = "", entry: dict | None = None) -> tuple[str, str, str]:
    s = str(slug or "")
    src = str((entry or {}).get("source") or "").lower()
    if s.startswith("apunkagames-") or src == "apunkagames":
        return "apunkagames", "ApunKaGames", store.APUNKAGAMES_SITE
    if s:
        return "oldgamesdownload", "OldGamesDownload", store.SITE
    return "local", "Local", ""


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
    detail = store.cached_detail(game["store"]) if game.get("store") else None
    detail = detail or {}
    entry = (store.catalog_entry(game["store"]) if game.get("store") and not detail else None) or {}
    genres = detail.get("genres") or ", ".join(entry.get("genres") or [])
    return {
        "id": game["id"],
        "name": game.get("name") or game["id"],
        "exe": str(exe),
        "folder": str(exe.parent),
        "installDir": str(install_root(game)),
        "inGames": in_games_dir(game),
        "exists": exe.is_file(),
        "running": is_running(game),
        "installing": is_installing(game),
        "fullscreen": bool(game.get("fullscreen")),
        "resolution": game.get("resolution") or "1024x768",
        "resolutions": RESOLUTIONS,
        "gpu": resolve_gpu(game.get("gpu")),
        "monitor": str(game.get("monitor") or settings().get("defaultMonitor") or "kogan"),
        "wined3d": bool(game.get("wined3d")),
        "cover": str(cover_path(game["id"])) if cover_path(game["id"]).is_file() else "",
        "dllOverrides": game.get("dllOverrides") or "",
        "configNote": config_note,
        "files": file_rows(game),
        "log": log_lines,
        "launchLog": launch_lines,
        "protonLog": str(proton_log),
        "store": game.get("store") or "",
        "about": detail.get("about") or [],
        "screenshots": (detail.get("screenshots") or [])[:12],
        "genres": genres,
        "developer": detail.get("developer") or entry.get("developer") or "",
        "publisher": detail.get("publisher") or entry.get("publisher") or "",
        "year": detail.get("year") or entry.get("year") or "",
        "playtime": int(game.get("playtime") or 0),
        "lastPlayed": float(game.get("lastPlayed") or 0),
        "health": game.get("health") or {},
        "editionLabel": store.SOURCE["editionLabel"] if game.get("store") else "",
        "sourceId": _source_info(str(game.get("store") or ""))[0],
        "source": _source_info(str(game.get("store") or ""))[1],
        "sourceUrl": _source_info(str(game.get("store") or ""))[2],
        "paused": game_paused(game),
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
    if MONITOR_STATE_PATH.is_file() and not any(is_running(item) and item.get("fullscreen") for item in library["games"]):
        restore_fullscreen_monitors(force=True)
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
            "monitors": available_monitors(),
            "games": games,
            "setup": setup_status(),
            "gamesDir": str(GAMES_DIR),
            "jobs": [public_job(job) for job in store.load_jobs() if job.get("state") in store.ACTIVE_JOB_STATES],
            "settings": settings(library),
            "protonVersions": [version["name"] for version in proton_versions()],
            "activity": read_activity(limit=60),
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
    for root in (GAMES_DIR, downloads()):
        if not root.is_dir():
            continue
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
    prefs = settings()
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
    if "prototype2" in exe.stem.lower() or "prototype 2" in name.lower():
        prefs_res = "1280x720"
    else:
        prefs_res = prefs["defaultResolution"]
    return {
        "id": game_id,
        "name": name,
        "exe": str(exe),
        "fullscreen": bool(prefs["defaultFullscreen"]),
        "resolution": prefs_res,
        "gpu": resolve_gpu(None if prefs["defaultGpu"] == "auto" else prefs["defaultGpu"]),
        "monitor": prefs.get("defaultMonitor") or "kogan",
        "dllOverrides": ",".join(overrides),
        "config": config,
        "files": files,
        **({"cpuLimit": "0-3"} if ("prototype2" in exe.stem.lower() or "prototype 2" in name.lower()) else {}),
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
    if is_installing(game):
        return fail(f"{game.get('name')} is still installing. Wait for setup to finish.")
    if is_running(game):
        return fail("Quit the game before removing it")
    library["games"] = [item for item in library["games"] if item["id"] != game["id"]]
    save_library(library)
    if body.get("deleteFiles"):
        root = install_root(game)
        if not in_games_dir(game) or root == GAMES_DIR:
            return ok({"message": f"Removed {game.get('name')}. Its files are outside {GAMES_DIR}, so they were left in place."})
        shutil.rmtree(root, ignore_errors=True)
        shutil.rmtree(steam_root() / "steamapps" / "compatdata" / game["id"], ignore_errors=True)
        for path in COVER_DIR.glob(f"{game['id']}.*"):
            path.unlink(missing_ok=True)
        if game.get("store"):
            (store.JOB_DIR / f"{game['store']}.json").unlink(missing_ok=True)
        return ok({"message": f"Uninstalled {game.get('name')} and deleted {root}"})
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
        apply_ini_resolution(game)
    if "gpu" in body:
        gpu = str(body["gpu"])
        choices = {item["id"] for item in available_gpus()}
        if gpu not in choices:
            return fail("That GPU is not on this machine")
        game["gpu"] = gpu
    if "monitor" in body:
        mon = str(body["monitor"]).strip() or "kogan"
        valid = {"kogan", "focused", "default"} | {item["id"] for item in available_monitors()}
        if mon not in valid:
            return fail(f"Unknown screen: {mon}")
        game["monitor"] = mon
    if "dllOverrides" in body:
        game["dllOverrides"] = str(body["dllOverrides"]).strip()
    if "wined3d" in body:
        game["wined3d"] = bool(body["wined3d"])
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


def detached(args: list[str]) -> None:
    subprocess.Popen(
        args,
        start_new_session=True,
        stdin=subprocess.DEVNULL,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )


def self_command(*args: str) -> None:
    detached([sys.executable, str(Path(__file__).resolve()), *args])


def setup_status() -> dict:
    drivers = {}
    for gpu in available_gpus():
        path = LIB32_DRIVER.get(gpu["id"])
        drivers[gpu["id"]] = bool(path and Path(path).exists())
    return {
        "steam": shutil.which("steam") is not None,
        "proton": proton_path() is not None,
        "lib32": drivers,
        "unpacker": shutil.which("bsdtar") is not None,
    }


def cmd_setup(body: dict) -> int:
    what = str(body.get("what") or "")
    terminal = shutil.which("omarchy-launch-floating-terminal-with-presentation")
    if what in ("steam", "drivers"):
        script = "omarchy-install-gaming-steam" if what == "steam" else "omarchy-install-gaming-gpu-lib32"
        if not terminal or not shutil.which(script):
            return fail(f"Run {script} in a terminal. This system does not have the Omarchy helper.")
        detached([terminal, script])
        return ok({"message": "A terminal opened. Type your password there to finish."})
    if what == "proton":
        if not shutil.which("steam"):
            return fail("Install Steam first")
        detached(["steam", f"steam://install/{PROTON_APP_ID}"])
        return ok({"message": "Steam is installing Proton Experimental. Press Install in the Steam window if it asks."})
    return fail("Use steam, proton, or drivers")


def cmd_move(body: dict) -> int:
    library = load_library()
    game = find_game(library, str(body.get("id") or ""))
    if game is None:
        return fail("That game is not in the library")
    if is_installing(game):
        return fail(f"{game.get('name')} is still installing. Wait for setup to finish.")
    if is_running(game):
        return fail("Quit the game before moving it")
    if in_games_dir(game):
        return ok({"message": f"{game.get('name')} is already in {GAMES_DIR}"})
    source = install_root(game)
    if not source.is_dir() or source in (Path.home(), downloads()):
        return fail(f"Could not find the game folder for {game.get('name')}")
    target = GAMES_DIR / folder_name(str(game.get("name") or source.name))
    if target.exists():
        return fail(f"{target} already exists")
    GAMES_DIR.mkdir(parents=True, exist_ok=True)
    shutil.move(str(source), str(target))

    def moved(value: str) -> str:
        try:
            return str(target / Path(value).relative_to(source))
        except ValueError:
            return value

    game["exe"] = moved(str(game.get("exe") or ""))
    config = game.get("config") or {}
    if config.get("path"):
        config["path"] = moved(str(config["path"]))
    game["installDir"] = str(target)
    save_library(library)
    return ok({"message": f"Moved {game.get('name')} to {target}", "game": public_game(game)})


def store_item(entry: dict, installed: dict, jobs: dict) -> dict:
    detail = store.cached_detail(entry["slug"]) or {}
    job = jobs.get(entry["slug"]) or {}
    src_id, src_name, src_url = _source_info(entry["slug"], entry)
    return {
        "slug": entry["slug"],
        "title": entry["title"],
        "cover": entry.get("cover") or detail.get("cover") or "",
        "year": entry.get("year") or "",
        "genres": ", ".join(entry.get("genres") or []),
        "developer": entry.get("developer") or "",
        "size": detail.get("size") or "",
        "bytes": detail.get("bytes") or 0,
        "purchase": bool(detail.get("purchase")),
        "known": bool(detail),
        "installed": installed.get(entry["slug"], ""),
        "job": job.get("state") or "",
        "progress": job_progress(job),
        "sourceId": src_id,
        "source": src_name,
        "sourceUrl": src_url,
        "edition": store.SOURCE["edition"],
        "editionLabel": store.SOURCE["editionLabel"],
    }


def job_progress(job: dict) -> float:
    if job.get("state") == "downloading" and job.get("total"):
        return min(1.0, float(job.get("received") or 0) / float(job["total"]))
    if job.get("state") == "installing":
        return float(job.get("progress") or 0)
    return 0.0


def public_job(job: dict) -> dict:
    return {
        "slug": job.get("slug") or "",
        "title": job.get("title") or job.get("slug") or "",
        "state": job.get("state") or "",
        "message": job.get("message") or "",
        "received": int(job.get("received") or 0),
        "total": int(job.get("total") or 0),
        "speed": float(job.get("speed") or 0),
        "progress": job_progress(job),
        "gameId": job.get("gameId") or "",
        "cover": job.get("cover") or "",
        "updated": float(job.get("updated") or 0),
    }


def _norm_tokens(text: str) -> tuple[str, str]:
    spaced = re.sub(r"[^a-z0-9]+", " ", text.lower()).strip()
    collapsed = spaced.replace(" ", "")
    return spaced, collapsed


def cmd_store(body: dict) -> int:
    import semantic  # only the store search needs numpy/Gemini embeddings
    catalog = store.load_catalog()
    sync = store.sync_state()
    if not catalog and not store.sync_running():
        self_command("--sync-store")
        sync = {"phase": "list", "done": 0, "total": 0}
    raw_query = str(body.get("query") or "").strip()
    query_spaced, query_collapsed = _norm_tokens(raw_query)
    genre = str(body.get("genre") or "")
    source_filter = str(body.get("source") or "").strip().lower()
    offset = max(0, int(body.get("offset") or 0))
    limit = max(1, min(2000, int(body.get("limit") or 120)))
    use_semantic = bool(body.get("semantic", True))
    keys = gemini_keys()
    sem_state = semantic.sync_state()
    sem_slugs, _ = semantic.load_index()
    if catalog and keys and not sem_slugs and not semantic.index_running():
        self_command("--index-semantic")
        sem_state = {"phase": "indexing", "done": 0, "total": len(catalog)}

    library = load_library()
    installed = {game["store"]: game["id"] for game in library["games"] if game.get("store")}
    jobs = {job["slug"]: job for job in store.load_jobs()}
    by_slug = {entry["slug"]: entry for entry in catalog}
    matches: list[dict] = []
    matched_slugs: set[str] = set()
    for entry in catalog:
        if source_filter and _source_info(entry["slug"], entry)[0] != source_filter:
            continue
        if genre and genre not in (entry.get("genres") or []):
            continue
        if query_spaced:
            name_spaced, name_collapsed = _norm_tokens(entry["title"])
            words_ok = all(word in name_spaced for word in query_spaced.split())
            collapsed_ok = bool(query_collapsed and query_collapsed in name_collapsed)
            if not words_ok and not collapsed_ok:
                continue
        matches.append(entry)
        matched_slugs.add(entry["slug"])

    semantic_scores: dict[str, float] = {}
    if query_spaced:
        matches.sort(
            key=lambda entry: (
                not entry["title"].lower().startswith(raw_query.lower()),
                not _norm_tokens(entry["title"])[1].startswith(query_collapsed),
                entry["title"].lower(),
            )
        )
        if use_semantic and keys and sem_slugs:
            for hit_slug, score in semantic.search(raw_query, keys, limit=80):
                semantic_scores[hit_slug] = score
                if hit_slug in matched_slugs:
                    continue
                entry = by_slug.get(hit_slug)
                if entry is None:
                    continue
                if source_filter and _source_info(entry["slug"], entry)[0] != source_filter:
                    continue
                if genre and genre not in (entry.get("genres") or []):
                    continue
                matches.append(entry)
                matched_slugs.add(hit_slug)
    elif body.get("featured"):
        import random

        picker = random.Random(time.strftime("%Y-%m-%d") + genre)
        pool = [entry for entry in matches if entry.get("cover")]
        sample = picker.sample(pool, min(len(pool), limit * 3))
        matches = [entry for entry in sample if not (store.cached_detail(entry["slug"]) or {}).get("purchase")]

    items = []
    for entry in matches[offset : offset + limit]:
        item = store_item(entry, installed, jobs)
        if entry["slug"] in semantic_scores:
            item["semanticScore"] = round(semantic_scores[entry["slug"]], 3)
        items.append(item)
    genres = sorted({name for entry in catalog for name in entry.get("genres") or []})
    return ok(
        {
            "total": len(matches),
            "catalogSize": len(catalog),
            "items": items,
            "genres": genres,
            "sources": [
                {"id": "oldgamesdownload", "name": "OldGamesDownload"},
                {"id": "apunkagames", "name": "ApunKaGames"},
            ],
            "sync": {key: sync.get(key) for key in ("phase", "done", "total")},
            "semantic": {
                "available": bool(keys),
                "indexed": len(sem_slugs),
                "phase": sem_state.get("phase") or ("done" if sem_slugs else "idle"),
                "done": sem_state.get("done") or len(sem_slugs),
                "total": sem_state.get("total") or len(catalog),
            },
            "jobs": [public_job(job) for job in jobs.values()],
        }
    )


def cmd_store_game(body: dict) -> int:
    slug = str(body.get("slug") or "")
    entry = store.catalog_entry(slug)
    if entry is None:
        return fail("That game is not in the store catalog")
    try:
        detail = store.game_detail(slug, entry.get("url"), refresh=bool(body.get("refresh")))
    except (OSError, urllib.error.URLError, TimeoutError, ValueError) as exc:
        return fail(f"Could not load the store page: {exc}")
    library = load_library()
    installed = {game["store"]: game["id"] for game in library["games"] if game.get("store")}
    jobs = {job["slug"]: job for job in store.load_jobs()}
    item = store_item(entry, installed, jobs)
    files = store.installable(detail)
    item.update(
        {
            "about": detail.get("about") or [],
            "screenshots": (detail.get("screenshots") or [])[:12],
            "publisher": detail.get("publisher") or entry.get("publisher") or "",
            "status": entry.get("status") or "",
            "files": [{"name": row["name"], "size": row["size"], "lang": ", ".join(row["lang"])} for row in files],
            "extras": [
                {"name": row["name"], "size": row["size"], "kind": row["groupTitle"] or row["group"]}
                for row in detail.get("files") or []
                if row.get("group") not in ("main", "documents")
            ],
            "instructions": files[0]["instructions"] if files else [],
            "job": public_job(jobs.get(slug) or {}) if slug in jobs else None,
        }
    )
    return ok({"game": item})


def cmd_install(body: dict) -> int:
    slug = str(body.get("slug") or "")
    entry = store.catalog_entry(slug)
    if entry is None:
        return fail("That game is not in the store catalog")
    library = load_library()
    for game in library["games"]:
        if game.get("store") == slug and Path(game.get("exe") or "").is_file():
            return ok({"message": f"{entry['title']} is already installed", "gameId": game["id"]})
    for job in store.load_jobs():
        if job.get("slug") == slug and job.get("state") in store.ACTIVE_JOB_STATES:
            return ok({"message": f"{entry['title']} is already downloading"})
    if not shutil.which("bsdtar"):
        return fail("bsdtar is missing. Install libarchive to unpack games.")
    try:
        detail = store.game_detail(slug, entry.get("url"))
    except (OSError, urllib.error.URLError, TimeoutError, ValueError) as exc:
        return fail(f"Could not load the store page: {exc}")
    files = store.installable(detail)
    if not files:
        if detail.get("purchase"):
            return fail(f"{entry['title']} is still sold, so the site has no download for it")
        return fail(f"{entry['title']} has no Windows download")
    wanted = str(body.get("file") or "")
    chosen = next((row for row in files if row["name"] == wanted), files[0])
    job = store.Job(slug)
    job.data = {"slug": slug}
    job.set(
        state="queued",
        title=entry["title"],
        file=chosen["name"],
        total=chosen.get("bytes") or 0,
        received=0,
        message="Starting",
        cover=entry.get("cover") or "",
    )
    self_command("--install", slug, chosen["name"])
    notify(
        entry["title"],
        f"Downloading ({chosen['size']})",
        tag="DOWNLOAD STARTED",
        glyph="\uf019",
        cover=entry.get("cover") or "",
    )
    return ok({"message": f"Downloading {entry['title']} ({chosen['size']})"})


def cmd_cancel(body: dict) -> int:
    slug = str(body.get("slug") or "")
    job = store.Job(slug)
    pid = job.data.get("pid")
    if pid and store.alive(pid):
        try:
            os.killpg(int(pid), signal.SIGTERM)
        except OSError:
            pass
    if body.get("forget"):
        job.path.unlink(missing_ok=True)
        return ok({"message": "Removed from downloads"})
    job.set(state="cancelled", message="Paused. Press Install to resume.", speed=0)
    return ok({"message": "Download paused"})


def cmd_store_sync(body: dict) -> int:
    if store.sync_running():
        return ok({"message": "The store is already refreshing"})
    self_command("--sync-store")
    return ok({"message": "Refreshing the store"})


def install_worker(slug: str, file_name: str) -> None:
    job = store.Job(slug)
    job.set(pid=os.getpid(), state="resolving", message="Finding the download", error="")
    prefs = settings()
    title = slug
    placeholder_id = ""
    try:
        entry = store.catalog_entry(slug) or {}
        title = entry.get("title") or slug
        log_event("install", f"Installing {title} ({file_name or 'default file'})")
        detail = store.game_detail(slug, entry.get("url"))
        files = store.installable(detail)
        chosen = next((row for row in files if row["name"] == file_name), files[0] if files else None)
        if chosen is None:
            raise store.InstallError("This game has no Windows download")
        links = dict(chosen.get("mirrors") or {})
        if not links:
            links = store.mirror_links(chosen["url"])
        if not any(links.get(k) for k in ("pixeldrain", "mediafire", "mega")):
            raise store.InstallError("This file has no working Pixeldrain, MediaFire, or MEGA mirror link.")

        # Put an installing placeholder in library.json right away so Play is locked until finished.
        library = load_library()
        existing = next((g for g in library["games"] if g.get("store") == slug), None)
        if existing is None:
            placeholder_id = unique_id(library, title)
            placeholder = fresh_game(title, Path(""), placeholder_id)
            placeholder["exe"] = ""
            placeholder["store"] = slug
            placeholder["installing"] = True
            library["games"].append(placeholder)
            save_library(library)
            if not cover_path(placeholder_id).is_file():
                save_cover(placeholder_id, detail.get("cover") or entry.get("cover") or "")
        else:
            placeholder_id = existing["id"]
            existing["installing"] = True
            save_library(library)

        cover_img = str(cover_path(placeholder_id)) if cover_path(placeholder_id).is_file() else (detail.get("cover") or entry.get("cover") or "")
        archive = store.DOWNLOAD_DIR / chosen["name"]
        if not archive.is_file():
            job.set(state="downloading", message="Downloading", total=chosen.get("bytes") or 0)
            last_err: Exception | None = None
            downloaded = False
            if links.get("pixeldrain") and not downloaded:
                try:
                    store.download(lambda: store.pixeldrain_direct(links["pixeldrain"]), archive, job, chosen.get("bytes") or 0)
                    downloaded = True
                except store.InstallError as exc:
                    last_err = exc
                    archive.with_name(archive.name + ".part").unlink(missing_ok=True)
            if links.get("mediafire") and not downloaded:
                try:
                    if last_err:
                        job.set(state="downloading", message="Trying MediaFire mirror", received=0)
                    store.download(lambda: store.mediafire_direct(links["mediafire"]), archive, job, chosen.get("bytes") or 0)
                    downloaded = True
                except store.InstallError as exc:
                    last_err = exc
                    archive.with_name(archive.name + ".part").unlink(missing_ok=True)
            if links.get("mega") and not downloaded:
                try:
                    if last_err:
                        job.set(state="downloading", message="Trying MEGA mirror", received=0)
                    store.mega_download(links["mega"], archive, job, chosen.get("bytes") or 0)
                    downloaded = True
                except store.InstallError as exc:
                    last_err = exc
            if not downloaded:
                raise last_err or store.InstallError("All download mirrors failed.")
            notify(
                title,
                f"Download complete ({chosen['size']}). Preparing installation...",
                tag="DOWNLOADED",
                glyph="\uf019",
                cover=cover_img,
            )

        job.set(state="installing", message="Unpacking and installing", progress=0, speed=0, gameId=placeholder_id)
        notify(
            title,
            f"Installing {title}...",
            tag="INSTALLING",
            glyph="\uf0ad",
            cover=cover_img,
        )
        target = store.extract(archive, GAMES_DIR / folder_name(title), job)
        steps = []
        for row in files:
            steps += row.get("instructions") or []
        kind, exe = store.find_exe(target, steps)
        if kind == "none":
            disc = store.unpack_disc(target)
            if disc is not None:
                kind, exe = store.find_exe(disc, steps)
        game_id = placeholder_id
        if kind == "setup" and exe is not None:
            job.set(state="setup", message="Running installer automatically...", gameId=game_id)
            exe = run_setup(exe, game_id)
            if exe is None:
                raise store.InstallError("The installer closed without installing a game .exe")
            apply_crack_files(target, exe)
        if exe is None:
            raise store.InstallError("Could not find the game's .exe in the download")
        library = load_library()
        saved = find_game(library, game_id)
        fresh = fresh_game(title, exe, game_id)
        fresh["store"] = slug
        fresh["installDir"] = str(target)
        fresh["installing"] = True
        if saved is not None:
            idx = library["games"].index(saved)
            library["games"][idx] = fresh
        else:
            library["games"].append(fresh)
        save_library(library)
        job.set(state="fixing", message="Checking the files the game needs", gameId=game_id)
        if not cover_path(game_id).is_file():
            save_cover(game_id, detail.get("cover") or entry.get("cover") or "")
        report = run_doctor(game_id, fix=bool(prefs["autoFix"]))
        if prefs["deleteArchives"]:
            archive.unlink(missing_ok=True)
        library = load_library()
        saved = find_game(library, game_id)
        if saved is not None:
            saved.pop("installing", None)
            save_library(library)
        note = f"{title} is ready to play."
        if report.get("fixed"):
            note += " Added " + ", ".join(report["fixed"]) + "."
        job.set(state="done", message=note, progress=1, finished=time.time())
        log_event("install", note, game_id)
        notify(
            title,
            note,
            tag="READY TO PLAY",
            glyph="\uf00c",
            cover=str(cover_path(game_id)) if cover_path(game_id).is_file() else (detail.get("cover") or entry.get("cover") or ""),
        )
    except store.InstallError as exc:
        if placeholder_id:
            lib = load_library()
            lib["games"] = [g for g in lib["games"] if not (g.get("id") == placeholder_id and not g.get("exe"))]
            save_library(lib)
        job.set(state="error", message=str(exc), speed=0)
        log_event("install", f"{title}: {exc}", level="error")
        notify(title, str(exc), urgent=True, tag="INSTALL FAILED", glyph="\uf071")
    except Exception as exc:  # noqa: BLE001 - the job file is the only place the UI can see this
        if placeholder_id:
            lib = load_library()
            lib["games"] = [g for g in lib["games"] if not (g.get("id") == placeholder_id and not g.get("exe"))]
            save_library(lib)
        job.set(state="error", message=f"Install failed: {exc}", speed=0)
        log_event("install", f"{title}: install failed: {exc}", level="error")
        notify(title, str(exc), urgent=True, tag="INSTALL FAILED", glyph="\uf071")


def apply_crack_files(target: Path, exe: Path) -> None:
    """Copy Crack/NoCD/NoDVD files shipped with an archive/repack into the installed game folder."""
    preferred = ("prophet", "flt", "codex", "plaza", "skidrow", "reloaded", "goldberg")
    roots = [target]
    if exe.parent != target:
        roots.append(exe.parent)
    seen: set[Path] = set()
    for root in roots:
        if not root.is_dir():
            continue
        for folder in root.rglob("*"):
            if folder in seen or not folder.is_dir():
                continue
            if folder.name.lower() not in ("crack", "nodvd", "nocd"):
                continue
            seen.add(folder)
            subdirs = [d for d in folder.iterdir() if d.is_dir()]
            chosen_root = folder
            if subdirs and not any(f.is_file() for f in folder.iterdir()):
                # Pick the most Proton-compatible release group folder when multiple exist (e.g. NoDVD/PROPHET)
                by_name = {d.name.lower(): d for d in subdirs}
                chosen_root = next((by_name[p] for p in preferred if p in by_name), subdirs[0])
            for src in chosen_root.rglob("*"):
                if not src.is_file():
                    continue
                rel = src.relative_to(chosen_root)
                dst = exe.parent / rel
                dst.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(src, dst)
                try:
                    os.chmod(dst, dst.stat().st_mode | 0o200)
                except OSError:
                    pass


def _scan_prefix_exe(drive: Path, started: float) -> Path | None:
    found = []
    for folder in (drive / "Program Files (x86)", drive / "Program Files", drive / "Games", drive):
        if not folder.is_dir():
            continue
        for path in folder.rglob("*.exe"):
            try:
                stat = path.stat()
            except OSError:
                continue
            try:
                rel_parts = [part.lower() for part in path.relative_to(drive).parts[:-1]]
                parts = {part.lower() for part in path.relative_to(folder).parent.parts}
            except ValueError:
                rel_parts, parts = [], set()
            if rel_parts and rel_parts[0] in ("windows", "users", "programdata"):
                continue
            if parts & store.SKIP_DIRS:
                continue
            if path.stem.lower() in ("iexplore", "wmplayer", "wordpad"):
                continue
            if stat.st_mtime >= started - 5 and stat.st_size > 150_000 and not store.SKIP_EXE.search(path.stem):
                is_launcher = "launcher" in path.stem.lower()
                found.append((not is_launcher, stat.st_size, path))
    found.sort(key=lambda item: (item[0], item[1]), reverse=True)
    return found[0][2] if found else None


def run_setup(setup: Path, game_id: str) -> Path | None:
    proton = proton_path()
    if proton is None:
        raise store.InstallError("Proton is not installed. Open Steam and install Proton Experimental.")
    prefix = steam_root() / "steamapps" / "compatdata" / game_id
    prefix.mkdir(parents=True, exist_ok=True)
    drive = prefix / "pfx" / "drive_c"
    env = launch_env({"id": game_id, "gpu": None, "dllOverrides": ""})
    # Try silent installer flags first (Inno Setup, NSIS) so repacks install hands-free.
    for silent_args in (
        ["/VERYSILENT", "/SUPPRESSMSGBOXES", "/NORESTART", "/SP-"],
        ["/S"],
    ):
        started = time.time()
        res = subprocess.run(
            [str(proton), "waitforexitandrun", setup.name, *silent_args],
            cwd=str(setup.parent),
            env=env,
            check=False,
            timeout=1800,
        )
        exe = _scan_prefix_exe(drive, started)
        if exe is not None and res.returncode == 0:
            return exe
    started = time.time()
    subprocess.run([str(proton), "waitforexitandrun", setup.name], cwd=str(setup.parent), env=env, check=False)
    return _scan_prefix_exe(drive, started)


def run_doctor(game_id: str, fix: bool) -> dict:
    library = load_library()
    game = find_game(library, game_id)
    if game is None:
        return {"ok": False, "problems": ["That game is not in the library"]}
    exe = Path(game.get("exe") or "")
    proton = proton_path()
    checks = []
    problems = []
    fixed = []
    status = setup_status()
    checks.append({"name": "Steam", "ok": status["steam"], "fix": "steam"})
    checks.append({"name": "Proton", "ok": status["proton"], "fix": "proton"})
    gpu = resolve_gpu(game.get("gpu"))
    driver_ok = status["lib32"].get(gpu, True)
    checks.append({"name": "32-bit graphics driver", "ok": driver_ok, "fix": "drivers"})
    checks.append({"name": "Game .exe", "ok": exe.is_file(), "fix": ""})
    if not status["steam"]:
        problems.append("Steam is not installed. Press Set up Steam.")
    if not status["proton"]:
        problems.append("Proton is not installed. Press Install Proton.")
    if not driver_ok:
        problems.append("The 32-bit driver for this GPU is missing. Press Install drivers, or pick the other GPU.")
    if not exe.is_file():
        problems.append(f"The game .exe is missing: {exe}")
        game["health"] = {"checked": time.time(), "problems": problems, "fixed": [], "checks": checks}
        save_library(library)
        return game["health"]

    machine, external, local = store.needed_dlls(exe)
    for dll_name, dll_path in list(local.items()):
        if dll_name.startswith(("binkw", "msvcp", "msvcr", "steam", "valve", "d3dx", "xinput")):
            continue
        _, sub_ext, _ = store.needed_dlls(dll_path)
        external |= {n for n in sub_ext if store.from_redist(n)}
    builtin = store.builtin_dlls(proton, machine)
    proton_log = Path.home() / f"steam-{game['id']}.log"
    launch_log = LOG_DIR / f"{game['id']}.launch.log"
    text = ""
    for path in (proton_log, launch_log):
        try:
            text += path.read_text(errors="replace")[-400_000:]
        except OSError:
            pass
    hints = store.log_findings(text)
    wanted = {name for name in external if not name.startswith(("api-ms-", "ext-ms-"))}
    wanted |= {name for name in hints["missing"] if name not in local}
    overrides = [part for part in (game.get("dllOverrides") or "").split(",") if part.strip()]
    for steam_dll in ("steam_api.dll", "steam_api64.dll"):
        if (exe.parent / steam_dll).is_file():
            stem = steam_dll.removesuffix(".dll")
            if not any(part.startswith(f"{stem}=") for part in overrides):
                overrides.append(f"{stem}=n")
                game["dllOverrides"] = ",".join(overrides)
    rows = game.get("files") or []
    for name in sorted(wanted):
        native_helper = re.fullmatch(r"d3dx9_\d+\.dll", name) is not None
        if name in builtin and not native_helper:
            continue
        source = None
        if store.from_redist(name):
            if not fix:
                problems.append(f"{name} is not next to the game")
                continue
            try:
                source = store.redist_dll(name, machine)
            except (store.InstallError, OSError) as exc:
                problems.append(f"Could not fetch {name}: {exc}")
                continue
        if source is None:
            if name not in builtin:
                problems.append(f"{name} is missing and is not part of Proton or DirectX")
            continue
        shutil.copy2(source, exe.parent / name)
        stem = name.removesuffix(".dll")
        if not any(part.split("=")[0].strip() == stem for part in overrides):
            overrides.append(f"{stem}=n")
        if not any(str(row.get("name", "")).lower() == name for row in rows):
            rows.append({"name": name, "required": True, "note": "DirectX helper added by the doctor"})
        fixed.append(name)
    if hints["dxvk"] and not game.get("wined3d"):
        if fix:
            game["wined3d"] = True
            fixed.append("OpenGL renderer (DXVK failed in the last run)")
        else:
            problems.append("DXVK failed in the last run. Turn on the OpenGL renderer.")
    if game.get("wined3d") and ("NtUserChangeDisplaySettings" in text or "Failed to set display mode" in text):
        if fix:
            game["wined3d"] = False
            fixed.append("DXVK renderer (OpenGL display mode failed)")
        else:
            problems.append("OpenGL display mode failed. Switch back to DXVK.")
    if hints["vulkan"]:
        problems.append("Vulkan failed to start. Try the other GPU or install the 32-bit drivers.")
    game["dllOverrides"] = ",".join(overrides)
    game["files"] = rows
    game["health"] = {
        "checked": time.time(),
        "problems": problems,
        "fixed": fixed,
        "checks": checks,
        "crash": hints["crash"][-1] if hints["crash"] else "",
    }
    save_library(library)
    if fixed:
        log_event("doctor", "Fixed " + ", ".join(fixed), game_id)
    for problem in problems:
        log_event("doctor", problem, game_id, "warn")
    return game["health"]


def cmd_doctor(body: dict) -> int:
    game_id = str(body.get("id") or "")
    if find_game(load_library(), game_id) is None:
        return fail("That game is not in the library")
    report = run_doctor(game_id, fix=bool(body.get("fix", True)))
    if report.get("fixed"):
        message = "Fixed: " + ", ".join(report["fixed"])
    elif report.get("problems"):
        message = report["problems"][0]
    else:
        message = "Everything the game needs is in place"
    return ok({"message": message, "health": report})


def game_size(game: dict) -> tuple[int, int]:
    match = re.fullmatch(r"(\d+)x(\d+)", str(game.get("resolution") or "1024x768"))
    if not match:
        return 1024, 768
    return int(match.group(1)), int(match.group(2))


def hypr_monitors() -> list[dict]:
    try:
        return json.loads(subprocess.check_output(["hyprctl", "monitors", "-j"], text=True, timeout=3))
    except (OSError, subprocess.CalledProcessError, json.JSONDecodeError):
        return []


def is_kogan_monitor(monitor: dict) -> bool:
    blob = " ".join(
        str(monitor.get(k) or "") for k in ("name", "make", "model", "description")
    ).lower()
    return "kogan" in blob


def monitor_label(monitor: dict) -> str:
    name = str(monitor.get("name") or "")
    if is_kogan_monitor(monitor):
        return f"Kogan ({name})"
    if name.startswith("eDP"):
        return f"Laptop ({name})"
    make = str(monitor.get("make") or "").strip().split(" ")[0]
    return f"{make} ({name})" if make else name


def available_monitors() -> list[dict]:
    items = []
    for mon in hypr_monitors():
        name = str(mon.get("name") or "")
        if not name:
            continue
        items.append(
            {
                "id": name,
                "name": monitor_label(mon),
                "description": str(mon.get("description") or ""),
                "kogan": is_kogan_monitor(mon),
            }
        )
    return items


def focused_monitor(monitors: list[dict] | None = None) -> dict | None:
    monitors = hypr_monitors() if monitors is None else monitors
    for monitor in monitors:
        if monitor.get("focused"):
            return monitor
    return monitors[0] if monitors else None


def kogan_monitor(monitors: list[dict] | None = None) -> dict | None:
    monitors = hypr_monitors() if monitors is None else monitors
    for monitor in monitors:
        if is_kogan_monitor(monitor):
            return monitor
    for monitor in monitors:
        if not str(monitor.get("name") or "").startswith("eDP"):
            return monitor
    return None


def resolve_monitor(choice: str | None = None) -> dict | None:
    monitors = hypr_monitors()
    if not monitors:
        return None
    picked = str(choice or "").strip()
    if not picked or picked == "default":
        picked = str(settings().get("defaultMonitor") or "kogan")
    if picked == "kogan":
        return kogan_monitor(monitors) or focused_monitor(monitors)
    if picked in ("focused", "auto"):
        return focused_monitor(monitors)
    exact = next((mon for mon in monitors if mon.get("name") == picked), None)
    return exact or kogan_monitor(monitors) or focused_monitor(monitors)


def load_monitor_state() -> dict:
    if not MONITOR_STATE_PATH.is_file():
        return {}
    try:
        data = json.loads(MONITOR_STATE_PATH.read_text())
        return data if isinstance(data, dict) else {}
    except (OSError, json.JSONDecodeError):
        return {}


def save_monitor_state(state: dict) -> None:
    CONFIG_DIR.mkdir(parents=True, exist_ok=True)
    if not state:
        MONITOR_STATE_PATH.unlink(missing_ok=True)
        return
    temporary = MONITOR_STATE_PATH.with_suffix(f".json.{os.getpid()}.tmp")
    temporary.write_text(json.dumps(state, indent=2) + "\n")
    temporary.replace(MONITOR_STATE_PATH)


def parse_mode(text: str) -> tuple[int, int, float] | None:
    match = re.fullmatch(r"(\d+)x(\d+)@([\d.]+)(?:Hz)?", str(text).strip())
    if not match:
        return None
    return int(match.group(1)), int(match.group(2)), float(match.group(3))


def pick_monitor_mode(monitor: dict, target_w: int, target_h: int) -> str | None:
    """Choose the best mode supported by the monitor (exact first, then tightest containing mode)."""
    current_rate = float(monitor.get("refreshRate") or 60.0)
    cur_w = int(monitor.get("width") or 0)
    cur_h = int(monitor.get("height") or 0)
    exact: list[float] = []
    fitting: list[tuple[int, int, float]] = []
    for raw in monitor.get("availableModes") or []:
        parsed = parse_mode(raw)
        if not parsed:
            continue
        mw, mh, rate = parsed
        if mw == target_w and mh == target_h:
            exact.append(rate)
        elif mw >= target_w and mh >= target_h and (mw * mh) < (cur_w * cur_h):
            fitting.append((mw, mh, rate))
    if exact:
        under_cap = [rate for rate in exact if rate <= current_rate + 0.05]
        chosen = max(under_cap) if under_cap else min(exact, key=lambda rate: abs(rate - current_rate))
        return f"{target_w}x{target_h}@{chosen:.2f}"
    if fitting:
        best_w, best_h, _ = min(fitting, key=lambda item: (item[0] * item[1], abs(item[2] - current_rate)))
        rates = [item[2] for item in fitting if item[0] == best_w and item[1] == best_h]
        under_cap = [rate for rate in rates if rate <= current_rate + 0.05]
        chosen = max(under_cap) if under_cap else min(rates, key=lambda rate: abs(rate - current_rate))
        return f"{best_w}x{best_h}@{chosen:.2f}"
    return None


def format_scale(scale: object) -> str:
    try:
        value = float(scale or 1)
    except (TypeError, ValueError):
        return "1"
    if value <= 0:
        return "1"
    return str(int(value)) if value.is_integer() else f"{value:.2f}"


def apply_hypr_monitor(output: str, mode: str, position: str, scale: object = 1) -> bool:
    scale_str = format_scale(scale)
    lua = f'hl.monitor({{ output = "{output}", mode = "{mode}", position = "{position}", scale = {scale_str} }})'
    try:
        result = subprocess.run(["hyprctl", "eval", lua], check=False, timeout=5, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        return result.returncode == 0
    except OSError:
        return False


def set_xrandr_primary(output: str) -> None:
    """Point XWayland's primary display at the chosen monitor so Wine opens there at 1:1 scale."""
    xrandr = shutil.which("xrandr")
    if not xrandr or not output:
        return
    try:
        subprocess.run(
            [xrandr, "--output", output, "--primary"],
            check=False,
            timeout=3,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
    except OSError:
        pass


def ensure_mouse_warp(game: dict) -> None:
    """Keep DirectInput/mouse locked inside the game window when lockMouse is enabled."""
    if not settings().get("lockMouse", True):
        return
    user_reg = steam_root() / "steamapps" / "compatdata" / game["id"] / "pfx" / "user.reg"
    if not user_reg.is_file():
        return
    try:
        text = user_reg.read_text(errors="replace")
    except OSError:
        return
    if "[Software\\\\Wine\\\\DirectInput]" in text:
        updated, count = re.subn(
            r'(\[Software\\\\Wine\\\\DirectInput\][^\[]*?"MouseWarpOverride"=)"[^"]*"',
            r'\g<1>"enable"',
            text,
            count=1,
            flags=re.S,
        )
        if count == 0:
            updated = text.replace(
                "[Software\\\\Wine\\\\DirectInput]",
                '[Software\\\\Wine\\\\DirectInput]\n"MouseWarpOverride"="enable"',
                1,
            )
    else:
        updated = text.rstrip() + '\n\n[Software\\\\Wine\\\\DirectInput]\n"MouseWarpOverride"="enable"\n'
    if updated != text:
        try:
            user_reg.write_text(updated)
        except OSError:
            pass


def prepare_fullscreen_monitor(game: dict, monitor: dict | None) -> str:
    """Switch the target monitor to match the game's resolution and confine cursor to it."""
    if not monitor or not monitor.get("name"):
        return ""
    name = str(monitor["name"])
    set_xrandr_primary(name)
    hypr_dispatch(f'hl.dsp.focus({{ monitor = "{name}" }})')
    sync_game_from_disk(game)
    target_w, target_h = game_size(game)
    cur_w = int(monitor.get("width") or 0)
    cur_h = int(monitor.get("height") or 0)
    target_x = int(monitor.get("x") or 0)
    target_y = int(monitor.get("y") or 0)
    position = f"{target_x}x{target_y}"
    state = load_monitor_state()

    desired_mode = pick_monitor_mode(monitor, target_w, target_h) if (cur_w, cur_h) != (target_w, target_h) else None
    if desired_mode:
        if name not in state:
            cur_rate = float(monitor.get("refreshRate") or 60.0)
            state[name] = {
                "gameId": game["id"],
                "output": name,
                "mode": f"{cur_w}x{cur_h}@{cur_rate:.2f}",
                "position": position,
                "scale": monitor.get("scale") or 1,
            }
        if apply_hypr_monitor(name, desired_mode, position, 1):
            cover_note(game, f"Switched {name} to {desired_mode} for fullscreen play.")

    if settings().get("lockMouse", True):
        offset_x = target_x - 200
        offset_y = target_y - 200
        for other in hypr_monitors():
            other_name = str(other.get("name") or "")
            if not other_name or other_name == name:
                continue
            other_w = int(other.get("width") or 0)
            other_h = int(other.get("height") or 0)
            other_rate = float(other.get("refreshRate") or 60.0)
            other_scale = other.get("scale") or 1
            other_pos = f"{int(other.get('x') or 0)}x{int(other.get('y') or 0)}"
            if other_name not in state:
                state[other_name] = {
                    "gameId": game["id"],
                    "output": other_name,
                    "mode": f"{other_w}x{other_h}@{other_rate:.2f}",
                    "position": other_pos,
                    "scale": other_scale,
                }
            logical_w = max(1, int(round(other_w / float(other_scale or 1))))
            logical_h = max(1, int(round(other_h / float(other_scale or 1))))
            offset_x -= logical_w
            offset_y -= logical_h
            apply_hypr_monitor(other_name, f"{other_w}x{other_h}@{other_rate:.2f}", f"{offset_x}x{offset_y}", other_scale)
            offset_x -= 100
            offset_y -= 100

    save_monitor_state(state)
    return name


def restore_fullscreen_monitors(game_id: str = "", force: bool = False) -> None:
    """Restore any monitor temporarily switched for a fullscreen game."""
    state = load_monitor_state()
    if not state:
        return
    if not force and game_id:
        library = load_library()
        if any(item["id"] != game_id and is_running(item) and item.get("fullscreen") for item in library["games"]):
            return
    remaining: dict = {}
    for output, saved in state.items():
        if not force and game_id and saved.get("gameId") not in (None, "", game_id):
            remaining[output] = saved
            continue
        if isinstance(saved, dict) and saved.get("output") and saved.get("mode"):
            apply_hypr_monitor(
                str(saved["output"]),
                str(saved["mode"]),
                str(saved.get("position") or "auto"),
                saved.get("scale") or 1,
            )
    save_monitor_state(remaining)


def launch_command(game: dict, proton: Path, exe: Path, monitor: dict | None = None) -> list[str]:
    command = [str(proton), "run", exe.name]
    cpu_limit = str(game.get("cpuLimit") or "").strip()
    if cpu_limit and shutil.which("taskset"):
        command = [shutil.which("taskset") or "taskset", "-c", cpu_limit, *command]
    if not (game.get("fullscreen") and game.get("gamescope")):
        return command
    gamescope = shutil.which("gamescope")
    if not gamescope:
        return command
    width, height = game_size(game)
    wrapped = [gamescope, "-f", "--force-windows-fullscreen", "-w", str(width), "-h", str(height), "-S", "stretch"]
    if monitor and monitor.get("width") and monitor.get("height"):
        scale = float(monitor.get("scale") or 1.0)
        out_w = max(1, int(round(float(monitor["width"]) / scale)))
        out_h = max(1, int(round(float(monitor["height"]) / scale)))
        wrapped += ["-W", str(out_w), "-H", str(out_h)]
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


def cover_window(game: dict, monitor_name: str = "") -> None:
    """Place the game window on the target monitor and force full-screen scaling."""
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
        monitor = next((item for item in monitors if monitor_name and item.get("name") == monitor_name), None)
        if monitor is None:
            monitor = next((item for item in monitors if item.get("focused")), None)
        if monitor is None and monitors:
            monitor = monitors[0]
        target = f"address:{address}"
        is_gamescope = "gamescope" in str((client or {}).get("class") or "").lower()
        want_fullscreen = bool(game.get("fullscreen"))
        target_mon_id = (monitor or {}).get("id")
        needs_move = target_mon_id is not None and client.get("monitor") != target_mon_id
        client_mode = 2 if is_gamescope else 0
        if want_fullscreen:
            needs_place = (
                not announced
                or (not is_gamescope and not client.get("floating"))
                or needs_move
                or client.get("fullscreen") != 2
                or client.get("fullscreenClient") != client_mode
            )
            if needs_place:
                if not is_gamescope and not client.get("floating"):
                    hypr_dispatch(f'hl.dsp.window.float({{ window = "{target}", action = "set" }})')
                if monitor and monitor.get("name") and needs_move:
                    hypr_dispatch(f'hl.dsp.window.move({{ window = "{target}", monitor = "{monitor["name"]}" }})')
                hypr_dispatch(f'hl.dsp.focus({{ window = "{target}" }})')
                hypr_dispatch(
                    'hl.dsp.window.fullscreen_state({ window = "'
                    + target
                    + f'", internal = 2, client = {client_mode}, action = "set", layout_aware = false }})'
                )
        elif needs_move and monitor and monitor.get("name"):
            hypr_dispatch(f'hl.dsp.window.move({{ window = "{target}", monitor = "{monitor["name"]}" }})')
            hypr_dispatch(f'hl.dsp.focus({{ window = "{target}" }})')
        if not announced:
            name = monitor_label(monitor) if monitor else "the focused monitor"
            kind = "Fullscreen is scaling" if want_fullscreen else "Placed"
            cover_note(game, f"{kind} the game on {name}.")
            announced = True
            if not want_fullscreen:
                return
    if not announced:
        cover_note(game, "Fullscreen could not find the game window.")


def watch_game(game_id: str) -> None:
    """Count playtime, and run the doctor when the game closes right after it starts."""
    started = time.time()
    seen = False
    while True:
        time.sleep(2)
        game = find_game(load_library(), game_id)
        if game is None:
            return
        running = is_running(game)
        if running:
            seen = True
        elapsed = time.time() - started
        if not running and (seen or elapsed > 90):
            break
    restore_fullscreen_monitors(game_id)
    library = load_library()
    game = find_game(library, game_id)
    if game is None:
        return
    if seen and (elapsed > 20 or time.time() - float(game.get("quitAt") or 0) < 30):
        played = max(0, int(elapsed - float(game.get("pausedFor") or 0)))
        game["playtime"] = int(game.get("playtime") or 0) + played
        game["pausedAt"] = 0
        save_library(library)
        duration_text = f"Played {played // 60} min {played % 60} s"
        log_event("session", f"Played {game.get('name')} for {played // 60} min {played % 60} s", game_id)
        if played >= 5:
            notify(
                str(game.get("name") or game_id),
                duration_text,
                tag="SESSION ENDED",
                glyph="\uf017",
                cover=str(cover_path(game_id)) if cover_path(game_id).is_file() else "",
            )
        return
    report = run_doctor(game_id, fix=bool(settings(library)["autoFix"]))
    if report.get("fixed"):
        text = f"The game closed after {int(elapsed)}s. Added {', '.join(report['fixed'])}. Press Play again."
    else:
        reason = report.get("crash") or (report.get("problems") or ["Open the Log tab for the reason."])[0]
        text = f"The game closed after {int(elapsed)}s. {reason}"
    cover_note(game, text)
    log_event("crash", text, game_id, "error")
    notify(
        f"{game.get('name')} closed",
        text,
        urgent=True,
        tag="FIXED & READY" if report.get("fixed") else "GAME CLOSED",
        glyph="\uf0ad" if report.get("fixed") else "\uf071",
        cover=str(cover_path(game_id)) if cover_path(game_id).is_file() else "",
    )


def start_cover(game: dict, monitor_name: str = "") -> None:
    """Run the scaler in its own process.

    A thread inside this command dies as soon as the command returns, which
    is before Proton has opened the game window.
    """
    args = [sys.executable, str(Path(__file__).resolve()), "--cover", game["id"]]
    if monitor_name:
        args.append(monitor_name)
    subprocess.Popen(
        args,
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
    if game.get("wined3d"):
        env["PROTON_USE_WINED3D"] = "1"
    else:
        env.pop("PROTON_USE_WINED3D", None)
    return env


def play_sound(event: str, force: bool = False) -> bool:
    """Play a UI sound effect (play, pause, resume, quit) without blocking."""
    prefs = settings()
    if not force:
        if not prefs.get("soundEnabled", True):
            return False
        key = f"sound{event.capitalize()}"
        if not prefs.get(key, True):
            return False
    try:
        volume = max(0, min(100, int(prefs.get("soundVolume", 80))))
    except (TypeError, ValueError):
        volume = 80
    if volume <= 0 and not force:
        return False
    if force and volume <= 0:
        volume = 80
    pack = str(prefs.get("soundPack") or "voice")
    sound_file = USER_SOUND_DIR / f"{event}.wav"
    if not sound_file.is_file():
        if pack == "chime":
            sound_file = SOUND_DIR / "chime" / f"{event}.wav"
        else:
            sound_file = SOUND_DIR / f"{event}.wav"
    if not sound_file.is_file():
        return False
    pw_play = shutil.which("pw-play")
    paplay = shutil.which("paplay")
    if pw_play:
        cmd = [pw_play, "--volume", f"{volume / 100:.2f}", str(sound_file)]
    elif paplay:
        cmd = [paplay, f"--volume={int(volume * 65536 / 100)}", str(sound_file)]
    else:
        return False
    try:
        subprocess.Popen(
            cmd,
            start_new_session=True,
            stdin=subprocess.DEVNULL,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
        return True
    except OSError:
        return False


def cmd_play(body: dict) -> int:
    library = load_library()
    game = find_game(library, str(body.get("id") or ""))
    if game is None:
        return fail("That game is not in the library")
    if is_installing(game):
        return fail(f"{game.get('name')} is still installing. Wait for setup to finish.")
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
    if "resolution" in game and game.get("config", {}).get("type") != "matrix-ini":
        apply_ini_resolution(game)
    ensure_mouse_warp(game)
    prefix = steam_root() / "steamapps" / "compatdata" / game["id"]
    prefix.mkdir(parents=True, exist_ok=True)
    LOG_DIR.mkdir(parents=True, exist_ok=True)
    launch_log = LOG_DIR / f"{game['id']}.launch.log"
    handle = launch_log.open("ab", buffering=0)
    monitor = resolve_monitor(game.get("monitor"))
    if game.get("fullscreen"):
        monitor_name = prepare_fullscreen_monitor(game, monitor)
    else:
        monitor_name = str((monitor or {}).get("name") or "")
        if monitor_name:
            set_xrandr_primary(monitor_name)
            hypr_dispatch(f'hl.dsp.focus({{ monitor = "{monitor_name}" }})')
    command = launch_command(game, proton, exe, monitor)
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
        restore_fullscreen_monitors(game["id"])
        return fail(f"Could not start Proton: {exc}")
    if game.get("fullscreen") or monitor_name:
        start_cover(game, monitor_name)
    self_command("--watch", game["id"])
    if not body.get("quiet"):
        play_sound("play")
    game["lastPlayed"] = time.time()
    game["pausedFor"] = 0
    game["pausedAt"] = 0
    save_library(library)
    mode = "fullscreen" if game.get("fullscreen") else "a window"
    mon_desc = monitor_label(monitor) if monitor else "focused screen"
    log_event("launch", f"Started {game.get('name')} in {mode} at {game.get('resolution')} on {mon_desc} / {resolve_gpu(game.get('gpu'))} with {proton.parent.name}", game["id"])
    notify(
        str(game.get("name") or game["id"]),
        f"{'Fullscreen' if game.get('fullscreen') else 'Windowed'} · {game.get('resolution')} · {mon_desc}",
        tag="NOW PLAYING",
        glyph="\uf04b",
        cover=str(cover_path(game["id"])) if cover_path(game["id"]).is_file() else "",
    )
    return ok({"message": f"Starting {game.get('name')} in {mode} at {game.get('resolution')} on {mon_desc}", "running": True})


def cmd_stop(body: dict) -> int:
    library = load_library()
    game = find_game(library, str(body.get("id") or ""))
    if game is None:
        return fail("That game is not in the library")
    pids = game_pids(game)
    if not pids:
        return ok({"message": f"{game.get('name')} is not running", "running": False})
    game["quitAt"] = time.time()
    save_library(library)
    signal_game(game, signal.SIGCONT)
    log_event("stop", f"Quit {game.get('name')}", game["id"])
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
    restore_fullscreen_monitors(game["id"])
    play_sound("quit")
    return ok({"message": f"Closed {game.get('name')}", "running": False})


def targets(library: dict, body: dict) -> list[dict]:
    game_id = str(body.get("id") or "")
    if game_id:
        game = find_game(library, game_id)
        return [game] if game is not None else []
    return [game for game in library["games"] if is_running(game)]


def cmd_pause(body: dict) -> int:
    library = load_library()
    games = [game for game in targets(library, body) if is_running(game)]
    if not games:
        return ok({"message": "No game is running", "paused": False, "games": []})
    names = []
    for game in games:
        if game_paused(game):
            continue
        signal_game(game, signal.SIGSTOP)
        game["pausedAt"] = time.time()
        names.append(game.get("name"))
        log_event("pause", f"Paused {game.get('name')}", game["id"])
    save_library(library)
    if names:
        play_sound("pause")
    return ok({"message": "Paused " + ", ".join(names) if names else "Already paused", "paused": True, "games": names})


def resume_games(library: dict, games: list[dict]) -> list[str]:
    names = []
    for game in games:
        if not game_paused(game):
            continue
        signal_game(game, signal.SIGCONT)
        started = float(game.get("pausedAt") or 0)
        if started:
            game["pausedFor"] = float(game.get("pausedFor") or 0) + max(0.0, time.time() - started)
        game["pausedAt"] = 0
        names.append(game.get("name"))
        log_event("resume", f"Resumed {game.get('name')}", game["id"])
    save_library(library)
    return names


def focus_game(game: dict) -> None:
    pids = set(game_pids(game))
    try:
        clients = json.loads(subprocess.check_output(["hyprctl", "clients", "-j"], text=True, timeout=3))
    except (OSError, subprocess.CalledProcessError, json.JSONDecodeError):
        return
    exe_name = Path(game.get("exe") or "").name
    client = next((item for item in clients if window_matches(item, exe_name, str(game.get("name") or "").lower(), pids)), None)
    if client and client.get("address"):
        hypr_dispatch(f'hl.dsp.focus({{ window = "address:{client["address"]}" }})')


def cmd_resume(body: dict) -> int:
    library = load_library()
    games = [game for game in targets(library, body) if is_running(game)]
    names = resume_games(library, games)
    if body.get("focus", True) and games:
        focus_game(games[0])
    if names:
        play_sound("resume")
    return ok({"message": "Resumed " + ", ".join(names) if names else "Nothing was paused", "paused": False, "games": names})


def cmd_kill(body: dict) -> int:
    library = load_library()
    game = find_game(library, str(body.get("id") or ""))
    if game is None:
        return fail("That game is not in the library")
    game["quitAt"] = time.time()
    save_library(library)
    signal_game(game, signal.SIGCONT)
    killed = signal_game(game, signal.SIGKILL)
    proton = proton_path()
    wineserver = proton.parent / "files" / "bin" / "wineserver" if proton else None
    prefix = steam_root() / "steamapps" / "compatdata" / game["id"] / "pfx"
    if wineserver and wineserver.is_file() and prefix.is_dir():
        env = dict(os.environ, WINEPREFIX=str(prefix))
        subprocess.run([str(wineserver), "-k"], env=env, check=False, timeout=10, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    time.sleep(0.3)
    log_event("kill", f"Force closed {game.get('name')} ({killed} processes)", game["id"], "warn")
    if is_running(game):
        return fail(f"{game.get('name')} is still running")
    restore_fullscreen_monitors(game["id"])
    play_sound("quit")
    return ok({"message": f"Force closed {game.get('name')}", "running": False})


def cmd_restart(body: dict) -> int:
    library = load_library()
    game = find_game(library, str(body.get("id") or ""))
    if game is None:
        return fail("That game is not in the library")
    if is_installing(game):
        return fail(f"{game.get('name')} is still installing. Wait for setup to finish.")
    if is_running(game):
        with open(os.devnull, "w") as quiet:
            stdout, sys.stdout = sys.stdout, quiet
            try:
                cmd_kill({"id": game["id"]})
            finally:
                sys.stdout = stdout
        time.sleep(1)
    return cmd_play({"id": game["id"]})


def cmd_status(body: dict) -> int:
    library = load_library()
    running = []
    for game in library["games"]:
        pids = game_pids(game)
        if not pids:
            continue
        paused = game_paused(game)
        session = time.time() - float(game.get("lastPlayed") or time.time()) - float(game.get("pausedFor") or 0)
        if paused and game.get("pausedAt"):
            session -= time.time() - float(game["pausedAt"])
        running.append({"id": game["id"], "name": game.get("name"), "paused": paused, "pids": pids, "session": max(0, int(session))})
    now = time.time()
    all_jobs = store.load_jobs()
    recent_jobs = [
        public_job(job)
        for job in all_jobs
        if job.get("state") in ("done", "error") and (now - float(job.get("updated") or 0)) < 60
    ]
    return ok(
        {
            "running": running,
            "protonReady": proton_path() is not None,
            "jobs": [public_job(job) for job in all_jobs if job.get("state") in store.ACTIVE_JOB_STATES],
            "recentJobs": recent_jobs,
        }
    )


def cmd_settings(body: dict) -> int:
    library = load_library()
    current = settings(library)
    changes = body.get("set") or {}
    if not isinstance(changes, dict):
        return fail("set must be an object")
    for key, value in changes.items():
        if key not in DEFAULT_SETTINGS:
            return fail(f"Unknown setting: {key}")
        if isinstance(DEFAULT_SETTINGS[key], bool) and not isinstance(value, bool):
            return fail(f"{key} must be true or false")
        if key == "defaultResolution" and value not in RESOLUTIONS:
            return fail("Pick one of: " + ", ".join(RESOLUTIONS))
        if key == "defaultGpu" and value != "auto" and value not in [gpu["id"] for gpu in available_gpus()]:
            return fail("That GPU is not in this machine")
        if key == "defaultMonitor":
            valid = {"kogan", "focused"} | {mon["id"] for mon in available_monitors()}
            if value not in valid:
                return fail(f"Unknown screen: {value}")
        if key == "proton" and value != "auto" and value not in [version["name"] for version in proton_versions()]:
            return fail("That Proton version is not installed")
        if key == "soundPack" and value not in ("steam", "xbox", "chime"):
            return fail("soundPack must be steam or chime")
        if key == "soundVolume":
            if isinstance(value, bool) or not isinstance(value, (int, float)):
                return fail("soundVolume must be a number from 0 to 100")
            value = max(0, min(100, int(value)))
        current[key] = value
    if changes:
        library["settings"] = current
        save_library(library)
        log_event("settings", "Changed " + ", ".join(f"{key} to {value}" for key, value in changes.items()))
    return ok(
        {
            "message": "Saved" if changes else "",
            "settings": current,
            "options": {
                "resolutions": RESOLUTIONS,
                "gpus": [{"id": "auto", "name": "Automatic"}] + available_gpus(),
                "monitors": [{"id": "kogan", "name": "Kogan (default)"}, {"id": "focused", "name": "Focused screen"}] + available_monitors(),
                "proton": ["auto"] + [version["name"] for version in proton_versions()],
            },
        }
    )


def cmd_logs(body: dict) -> int:
    kind = str(body.get("kind") or "activity")
    game_id = str(body.get("id") or "")
    limit = max(1, min(int(body.get("lines") or 200), 2000))
    errors = bool(body.get("errors"))
    if kind == "activity":
        rows = read_activity(game_id, limit * 4 if errors else limit)
        if errors:
            rows = [row for row in rows if row.get("level") in ("warn", "error")]
        lines = [
            f"{time.strftime('%Y-%m-%d %H:%M:%S', time.localtime(row['t']))}  {row.get('level', 'info').upper():5}  {row.get('kind', '')}: {row.get('message', '')}"
            for row in rows[-limit:]
        ]
        return ok({"kind": kind, "path": str(ACTIVITY_PATH), "lines": lines, "rows": rows[-limit:]})
    if not game_id:
        return fail("Pass the game id for launch and proton logs")
    path = LOG_DIR / f"{game_id}.launch.log" if kind == "launch" else Path.home() / f"steam-{game_id}.log"
    if kind not in ("launch", "proton"):
        return fail("Use activity, launch, or proton")
    try:
        with path.open("rb") as handle:
            handle.seek(max(0, path.stat().st_size - 1_000_000))
            lines = handle.read().decode(errors="replace").splitlines()
    except OSError:
        lines = []
    if errors:
        lines = [line for line in lines if ERROR_LINE.search(line) and not HARMLESS_LINE.search(line)]
    return ok({"kind": kind, "path": str(path), "lines": lines[-limit:]})


def cmd_open(body: dict) -> int:
    what = str(body.get("what") or "game")
    if what == "games":
        target = GAMES_DIR
    elif what == "logs":
        target = LOG_DIR
    else:
        game = find_game(load_library(), str(body.get("id") or ""))
        if game is None:
            return fail("That game is not in the library")
        target = steam_root() / "steamapps" / "compatdata" / game["id"] / "pfx" / "drive_c" if what == "prefix" else install_root(game)
    target.mkdir(parents=True, exist_ok=True)
    detached(["xdg-open", str(target)])
    return ok({"message": f"Opened {target}"})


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
            "description": "Game launcher for Windows games on Omarchy: store, one-click install, Proton, pause and resume, automatic fixes, and logs.",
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
                {
                    "name": "remove",
                    "command": ["game-manager", "api", "remove"],
                    "input": {"type": "object", "required": ["id"], "properties": {"id": {"type": "string"}, "deleteFiles": {"type": "boolean"}}},
                },
                {"name": "move", "command": ["game-manager", "api", "move"], "input": {"type": "object", "required": ["id"], "properties": {"id": {"type": "string"}}}},
                {
                    "name": "doctor",
                    "command": ["game-manager", "api", "doctor"],
                    "input": {"type": "object", "required": ["id"], "properties": {"id": {"type": "string"}, "fix": {"type": "boolean"}}},
                },
                {
                    "name": "store",
                    "command": ["game-manager", "api", "store"],
                    "input": {
                        "type": "object",
                        "properties": {"query": {"type": "string"}, "genre": {"type": "string"}, "offset": {"type": "integer"}, "limit": {"type": "integer"}},
                    },
                },
                {"name": "store_game", "command": ["game-manager", "api", "store_game"], "input": {"type": "object", "required": ["slug"], "properties": {"slug": {"type": "string"}}}},
                {
                    "name": "install",
                    "command": ["game-manager", "api", "install"],
                    "input": {"type": "object", "required": ["slug"], "properties": {"slug": {"type": "string"}, "file": {"type": "string"}}},
                },
                {
                    "name": "cancel",
                    "command": ["game-manager", "api", "cancel"],
                    "input": {"type": "object", "required": ["slug"], "properties": {"slug": {"type": "string"}, "forget": {"type": "boolean"}}},
                },
                {"name": "store_sync", "command": ["game-manager", "api", "store_sync"], "input": {"type": "object"}},
                {
                    "name": "setup",
                    "command": ["game-manager", "api", "setup"],
                    "input": {"type": "object", "required": ["what"], "properties": {"what": {"type": "string", "enum": ["steam", "proton", "drivers"]}}},
                },
                {"name": "status", "command": ["game-manager", "api", "status"], "input": {"type": "object"}},
                {"name": "pause", "command": ["game-manager", "api", "pause"], "input": {"type": "object", "properties": {"id": {"type": "string"}}}},
                {"name": "resume", "command": ["game-manager", "api", "resume"], "input": {"type": "object", "properties": {"id": {"type": "string"}, "focus": {"type": "boolean"}}}},
                {"name": "kill", "command": ["game-manager", "api", "kill"], "input": {"type": "object", "required": ["id"], "properties": {"id": {"type": "string"}}}},
                {"name": "restart", "command": ["game-manager", "api", "restart"], "input": {"type": "object", "required": ["id"], "properties": {"id": {"type": "string"}}}},
                {
                    "name": "settings",
                    "command": ["game-manager", "api", "settings"],
                    "input": {"type": "object", "properties": {"set": {"type": "object", "properties": {key: {"type": "boolean" if isinstance(value, bool) else "string"} for key, value in DEFAULT_SETTINGS.items()}}}},
                },
                {
                    "name": "logs",
                    "command": ["game-manager", "api", "logs"],
                    "input": {
                        "type": "object",
                        "properties": {
                            "kind": {"type": "string", "enum": ["activity", "launch", "proton"]},
                            "id": {"type": "string"},
                            "lines": {"type": "integer"},
                            "errors": {"type": "boolean"},
                        },
                    },
                },
                {
                    "name": "open",
                    "command": ["game-manager", "api", "open"],
                    "input": {"type": "object", "properties": {"what": {"type": "string", "enum": ["game", "prefix", "games", "logs"]}, "id": {"type": "string"}}},
                },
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
    "move": cmd_move,
    "doctor": cmd_doctor,
    "store": cmd_store,
    "store_game": cmd_store_game,
    "install": cmd_install,
    "cancel": cmd_cancel,
    "store_sync": cmd_store_sync,
    "setup": cmd_setup,
    "status": cmd_status,
    "pause": cmd_pause,
    "resume": cmd_resume,
    "kill": cmd_kill,
    "restart": cmd_restart,
    "settings": cmd_settings,
    "sound": lambda body: ok({"played": play_sound(str(body.get("event") or "play"), force=bool(body.get("force", True)))}),
    "logs": cmd_logs,
    "open": cmd_open,
}


def main(argv: list[str]) -> int:
    if argv and argv[0] == "--covers":
        try:
            fetch_metadata()
        finally:
            (CONFIG_DIR / ".metadata-running").unlink(missing_ok=True)
        return 0
    if argv and argv[0] == "--sync-store":
        import semantic
        try:
            store.sync_catalog()
            keys = gemini_keys()
            if keys and not semantic.index_running():
                semantic.build_index(keys)
        except Exception as exc:  # noqa: BLE001 - the state file is the only place the UI can see this
            store.write_json(store.SYNC_PATH, {"phase": "error", "error": str(exc)})
        return 0
    if argv and argv[0] == "--index-semantic":
        import semantic
        try:
            keys = gemini_keys()
            if keys:
                semantic.build_index(keys)
        except Exception as exc:  # noqa: BLE001
            store.write_json(semantic.SYNC_PATH, {"phase": "error", "error": str(exc)})
        return 0
    if argv and argv[0] == "--install" and len(argv) > 2:
        install_worker(argv[1], argv[2])
        return 0
    if argv and argv[0] == "--watch" and len(argv) > 1:
        watch_game(argv[1])
        return 0
    if argv and argv[0] == "--cover" and len(argv) > 1:
        game = find_game(load_library(), argv[1])
        if game is not None:
            cover_window(game, argv[2] if len(argv) > 2 else "")
        return 0
    if len(argv) < 2 or argv[0] != "api" or argv[1] not in COMMANDS:
        return fail("Use: game-manager api " + "|".join(COMMANDS))
    body: dict = {}
    if len(argv) > 2 and argv[2]:
        try:
            body = json.loads(argv[2])
        except json.JSONDecodeError as exc:
            return fail(f"The JSON argument could not be read: {exc}")
        if not isinstance(body, dict):
            return fail("The JSON argument must be an object")
    try:
        return COMMANDS[argv[1]](body)
    except RuntimeError as exc:
        return fail(str(exc))


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
