"""Store, downloads, and file checks for Game Manager.

The catalog is a public archive of classic Windows games. Its downloads are
highly compressed editions served from MediaFire. DirectX helper DLLs that a
game expects are taken from Microsoft's DirectX June 2010 redistributable.
"""

from __future__ import annotations

import base64
import gzip
import html
import json
import os
import re
import shutil
import struct
import subprocess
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


def ThreadPoolExecutor(*args, **kwargs):  # noqa: N802 - drop-in for concurrent.futures.ThreadPoolExecutor
    return _importlib.import_module("concurrent.futures").ThreadPoolExecutor(*args, **kwargs)

CONFIG_DIR = Path.home() / ".config" / "game-manager"
GAMES_DIR = Path.home() / "Games"
DOWNLOAD_DIR = GAMES_DIR / ".downloads"
CATALOG_PATH = CONFIG_DIR / "catalog.json"
DETAIL_DIR = CONFIG_DIR / "store"
JOB_DIR = CONFIG_DIR / "jobs"
SYNC_PATH = CONFIG_DIR / "store-sync.json"
REDIST_DIR = CONFIG_DIR / "redist"

SITE = "https://oldgamesdownload.com"
APUNKAGAMES_SITE = "https://www.apunkagames.vip"
# Every game in this catalog is a repacked, highly compressed edition. A second
# source with full editions would add its own entry here.
SOURCE = {"id": "classic", "name": "Classic PC", "edition": "compressed", "editionLabel": "Highly compressed"}
WINDOWS_PLATFORM = 6056
DETAIL_VERSION = 3
USER_AGENT = "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130 Safari/537.36"
DIRECTX_URL = (
    "https://download.microsoft.com/download/8/4/A/84A35BF1-DAFE-4AE8-82AF-AD2AE20B6B14/"
    "directx_Jun2010_redist.exe"
)
ARCHIVE_SUFFIXES = (".zip", ".7z", ".rar", ".iso", ".tar", ".gz", ".xz", ".7z.001", ".zip.001")
REDIST_NAMES = (
    r"d3dx9_\d+",
    r"d3dx10(_\d+)?",
    r"d3dx11_\d+",
    r"d3dcompiler_\d+",
    r"xinput1_\d",
    r"x3daudio1_\d",
    r"xactengine\d_\d",
    r"xaudio2_\d",
    r"xapofx1_\d",
)
SKIP_EXE = re.compile(
    r"(setup|install|unins|uninst|config|dxsetup|dxwebsetup|vcredist|dotnet|redist|crash|report|"
    r"update|patch|regist|autorun|keygen|ereg|directx|physx|benchmark|editor|server|unwise|"
    r"^net$|^msxml|^steam$|openal|gamespy|punkbuster|securom)",
    re.I,
)
SKIP_DIRS = {
    "redist", "_commonredist", "commonredist", "directx", "support",
    "dotnet", "vcredist", "prereq", "prereqs", "tools", "extras", "manual", "goodies", "steam",
    "crack", "cracks", "nocd", "nodvd",
}
ACTIVE_JOB_STATES = ("queued", "resolving", "downloading", "installing", "setup", "fixing")


class InstallError(Exception):
    pass


def read_json(path: Path, default):
    try:
        return json.loads(path.read_text())
    except (OSError, ValueError):
        return default


def write_json(path: Path, data) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_name(f".{path.name}.{os.getpid()}.tmp")
    temporary.write_text(json.dumps(data))
    temporary.replace(path)


def alive(pid) -> bool:
    try:
        os.kill(int(pid), 0)
    except (OSError, TypeError, ValueError):
        return False
    return True


def fetch(url: str, timeout: int = 30, headers: dict | None = None):
    request = urllib.request.Request(
        url, headers={"User-Agent": USER_AGENT, "Accept-Encoding": "gzip", **(headers or {})}
    )
    with urllib.request.urlopen(request, timeout=timeout) as response:
        data = response.read()
        if response.headers.get("Content-Encoding") == "gzip":
            data = gzip.decompress(data)
        return data, response.headers


def fetch_text(url: str) -> str:
    return fetch(url)[0].decode("utf-8", "replace")


def fetch_json(url: str):
    data, headers = fetch(url)
    return json.loads(data), headers


def strip_tags(text: str) -> str:
    return re.sub(r"\s+", " ", html.unescape(re.sub(r"<[^>]+>", " ", text))).strip()


def size_bytes(text: str | None) -> int:
    match = re.match(r"\s*([\d.,]+)\s*(KB|MB|GB|TB|B)\b", text or "", re.I)
    if not match:
        return 0
    units = {"B": 1, "KB": 1024, "MB": 1024**2, "GB": 1024**3, "TB": 1024**4}
    return int(float(match.group(1).replace(",", "")) * units[match.group(2).upper()])


def human_size(count: int) -> str:
    value = float(count)
    for unit in ("B", "KB", "MB", "GB"):
        if value < 1024 or unit == "GB":
            return f"{value:.0f} {unit}" if unit in ("B", "KB") else f"{value:.1f} {unit}"
        value /= 1024
    return f"{value:.1f} GB"


# ---------------------------------------------------------------- catalog


def load_catalog() -> list[dict]:
    data = read_json(CATALOG_PATH, {})
    return data.get("games") or [] if isinstance(data, dict) else []


def catalog_entry(slug: str) -> dict | None:
    for entry in load_catalog():
        if entry.get("slug") == slug:
            return entry
    return None


def sync_state() -> dict:
    state = read_json(SYNC_PATH, {})
    if not isinstance(state, dict):
        state = {}
    if state.get("phase") in ("list", "details") and not alive(state.get("pid")):
        state["phase"] = "stopped"
    return state


def sync_running() -> bool:
    return sync_state().get("phase") in ("list", "details")


def _first(names: dict, ids) -> str:
    for item in ids or []:
        if item in names:
            return names[item]
    return ""


def sync_catalog() -> None:
    state = {"phase": "list", "done": 0, "total": 0, "pid": os.getpid(), "started": time.time()}
    write_json(SYNC_PATH, state)
    fields = "id,slug,link,title,genre,release_year,developer,publisher,game_status,yoast_head_json.og_image"
    raw: list[dict] = []
    page, pages = 1, 1
    while page <= pages:
        data, headers = fetch_json(
            f"{SITE}/wp-json/wp/v2/game?platform={WINDOWS_PLATFORM}&per_page=100&page={page}"
            f"&orderby=title&order=asc&_fields={fields}"
        )
        pages = int(headers.get("X-WP-TotalPages") or 1)
        raw.extend(data)
        state.update(done=page, total=pages)
        write_json(SYNC_PATH, state)
        page += 1

    terms: dict[str, dict] = {}
    for taxonomy in ("genre", "release_year", "developer", "publisher", "game_status"):
        ids = sorted({item for game in raw for item in game.get(taxonomy) or []})
        names: dict[int, str] = {}
        for start in range(0, len(ids), 100):
            chunk = ",".join(str(item) for item in ids[start : start + 100])
            data, _ = fetch_json(f"{SITE}/wp-json/wp/v2/{taxonomy}?include={chunk}&per_page=100&_fields=id,name")
            names.update({term["id"]: html.unescape(term["name"]) for term in data})
        terms[taxonomy] = names

    entries = []
    for game in raw:
        images = (game.get("yoast_head_json") or {}).get("og_image") or [{}]
        entries.append(
            {
                "slug": game["slug"],
                "title": html.unescape(game["title"]["rendered"]),
                "url": game["link"],
                "cover": images[0].get("url", "") if images else "",
                "genres": [terms["genre"][item] for item in game.get("genre") or [] if item in terms["genre"]],
                "year": _first(terms["release_year"], game.get("release_year")),
                "developer": _first(terms["developer"], game.get("developer")),
                "publisher": _first(terms["publisher"], game.get("publisher")),
                "status": _first(terms["game_status"], game.get("game_status")),
            }
        )
    write_json(CATALOG_PATH, {"synced": time.time(), "games": entries})

    apunka_entries = sync_apunkagames(state)
    if apunka_entries:
        seen_slugs = {e["slug"] for e in entries}
        for e in apunka_entries:
            if e["slug"] not in seen_slugs:
                entries.append(e)
                seen_slugs.add(e["slug"])
        entries.sort(key=lambda item: str(item.get("title") or "").lower())
        write_json(CATALOG_PATH, {"synced": time.time(), "games": entries})

    todo = [entry for entry in entries if not detail_fresh(entry["slug"])]
    state.update(phase="details", done=len(entries) - len(todo), total=len(entries))
    write_json(SYNC_PATH, state)

    def one(entry: dict) -> None:
        try:
            game_detail(entry["slug"], entry["url"], refresh=True)
        except (OSError, urllib.error.URLError, ValueError, TimeoutError):
            pass

    with ThreadPoolExecutor(max_workers=4) as pool:
        for _ in pool.map(one, todo):
            state["done"] += 1
            if state["done"] % 25 == 0:
                write_json(SYNC_PATH, state)
    state.update(phase="done", finished=time.time())
    write_json(SYNC_PATH, state)


# ---------------------------------------------------------------- game pages


def detail_path(slug: str) -> Path:
    return DETAIL_DIR / f"{slug}.json"


def detail_fresh(slug: str) -> bool:
    cached = read_json(detail_path(slug), None)
    return isinstance(cached, dict) and cached.get("v") == DETAIL_VERSION


def cached_detail(slug: str) -> dict | None:
    cached = read_json(detail_path(slug), None)
    if isinstance(cached, dict) and cached.get("v") == DETAIL_VERSION:
        return cached
    return None


def _clean_apunka_title(raw_title: str) -> str:
    title = html.unescape(raw_title or "").strip()
    title = re.sub(r"\s*[\(\[]?(?:free download|pc game|highly compressed|full version|repack|\d+(?:\.\d+)?\s*(?:gb|mb))[\)\]]?", "", title, flags=re.I)
    title = re.sub(r"\s*[-–|:]+\s*$", "", title)
    return re.sub(r"\s+", " ", title).strip() or html.unescape(raw_title or "").strip()


def _apunka_mirrors(content_html: str) -> dict[str, str]:
    mirrors: dict[str, str] = {}
    for url in re.findall(r'href=["\'](https?://[^"\']+)["\']', content_html or "", re.I):
        low = url.lower()
        if "pixeldrain.com/" in low and "pixeldrain" not in mirrors:
            mirrors["pixeldrain"] = html.unescape(url)
        elif "mediafire.com/" in low and "/folder/" not in low and "mediafire" not in mirrors:
            mirrors["mediafire"] = html.unescape(url)
        elif ("mega.nz/" in low or "mega.co.nz/" in low) and "/folder/" not in low and "#f!" not in low.lower() and "mega" not in mirrors:
            mirrors["mega"] = html.unescape(url)
    return mirrors


def _parse_apunka_post(post: dict, cats: dict[int, str], verify_pixeldrain: bool = False) -> tuple[dict | None, dict | None]:
    content = (post.get("content") or {}).get("rendered") or ""
    mirrors = _apunka_mirrors(content)
    if not mirrors:
        return None, None
    post_slug = str(post.get("slug") or "")
    slug = f"apunkagames-{post_slug}"
    title = _clean_apunka_title((post.get("title") or {}).get("rendered") or post_slug)
    cover = str(post.get("jetpack_featured_media_url") or "")
    imgs = [html.unescape(u) for u in re.findall(r'<img[^>]+src=["\'](https?://[^"\']+)["\']', content, re.I)]
    if not cover and imgs:
        cover = imgs[0]
    genres = [cats[c] for c in (post.get("categories") or []) if c in cats]
    plain = strip_tags(content)
    plain = re.sub(r"If you are searching the highly compressed pc games on the internet.*?(?:android devices|procedure is given under the post[^.]*\.)", "", plain, flags=re.I | re.S).strip()
    sentences = [s.strip() for s in re.split(r"(?<=[.!?])\s+", plain[:900]) if len(s.strip()) > 15]
    about = [" ".join(sentences[:3])] if sentences else ([plain[:400].strip()] if plain[:400].strip() else [])
    if len(sentences) > 3:
        about.append(" ".join(sentences[3:6]))
    size_match = re.search(r"\b(\d+(?:\.\d+)?\s*(?:GB|MB))\b", (post.get("title") or {}).get("rendered") or "" + " " + plain[:400], re.I)
    size_str = size_match.group(1).upper() if size_match else ""
    total_bytes = size_bytes(size_str)
    primary_url = mirrors.get("pixeldrain") or mirrors.get("mediafire") or mirrors.get("mega") or ""
    fname = f"{post_slug}.rar"
    if verify_pixeldrain and mirrors.get("pixeldrain"):
        try:
            info = pixeldrain_info(mirrors["pixeldrain"])
            if info.get("name"):
                fname = info["name"]
            if info.get("size"):
                total_bytes = int(info["size"])
                size_str = human_size(total_bytes)
        except InstallError:
            pass
    if not fname.lower().endswith(ARCHIVE_SUFFIXES):
        fname += ".rar"
    entry = {
        "slug": slug,
        "title": title,
        "url": str(post.get("link") or f"{APUNKAGAMES_SITE}/{post_slug}/"),
        "cover": cover,
        "genres": genres,
        "year": "",
        "developer": "",
        "publisher": "",
        "status": "ApunKaGames",
        "source": "apunkagames",
    }
    detail = {
        "slug": slug,
        "v": DETAIL_VERSION,
        "fetched": time.time(),
        "title": title,
        "cover": cover,
        "about": about,
        "genres": genres,
        "screenshots": [u for u in imgs if u != cover][:6],
        "files": [
            {
                "group": "main",
                "name": fname,
                "size": size_str or "Compressed",
                "bytes": total_bytes,
                "url": primary_url,
                "mirrors": mirrors,
                "lang": "EN",
                "instructions": [],
            }
        ],
    }
    return entry, detail


def sync_apunkagames(state: dict | None = None) -> list[dict]:
    cats: dict[int, str] = {}
    try:
        cat_data, _ = fetch_json(f"{APUNKAGAMES_SITE}/wp-json/wp/v2/categories?per_page=100&_fields=id,name")
        cats = {int(c["id"]): html.unescape(c["name"]) for c in cat_data if isinstance(c, dict)}
    except (OSError, urllib.error.URLError, ValueError, TimeoutError):
        pass
    fields = "id,slug,link,title,content,categories,jetpack_featured_media_url"
    raw: list[dict] = []
    page, pages = 1, 1
    while page <= pages:
        try:
            data, headers = fetch_json(
                f"{APUNKAGAMES_SITE}/wp-json/wp/v2/posts?per_page=100&page={page}&_fields={fields}"
            )
        except (OSError, urllib.error.URLError, ValueError, TimeoutError):
            break
        pages = int(headers.get("X-WP-TotalPages") or 1)
        if isinstance(data, list):
            raw.extend(data)
        if state is not None:
            state.update(phase="list", done=page, total=pages)
            write_json(SYNC_PATH, state)
        page += 1
    entries: list[dict] = []
    for post in raw:
        entry, detail = _parse_apunka_post(post, cats, verify_pixeldrain=False)
        if entry and detail:
            entries.append(entry)
            write_json(detail_path(entry["slug"]), detail)
    return entries


def game_detail(slug: str, url: str | None = None, refresh: bool = False) -> dict:
    if not refresh:
        cached = cached_detail(slug)
        if cached:
            return cached
    if slug.startswith("apunkagames-"):
        post_slug = slug.removeprefix("apunkagames-")
        data, _ = fetch_json(
            f"{APUNKAGAMES_SITE}/wp-json/wp/v2/posts?slug={urllib.parse.quote(post_slug)}"
            "&_fields=id,slug,link,title,content,categories,jetpack_featured_media_url"
        )
        if isinstance(data, list) and data:
            entry, detail = _parse_apunka_post(data[0], {}, verify_pixeldrain=True)
            if detail:
                write_json(detail_path(slug), detail)
                return detail
        raise InstallError("Could not load ApunKaGames details for this game.")
    page = fetch_text(url or f"{SITE}/game/{slug}/")
    detail = parse_game_page(page)
    detail.update(slug=slug, v=DETAIL_VERSION, fetched=time.time())
    write_json(detail_path(slug), detail)
    return detail


def file_rank(item: dict) -> tuple:
    name = item["name"].lower()
    if "preinstalled" in name:
        kind = 0
    elif "_files" in name or "files_" in name:
        kind = 1
    elif "setup" in name or "install" in name:
        kind = 2
    elif "iso" in name or "_cd" in name or "dvd" in name or "disc" in name:
        kind = 4
    else:
        kind = 3
    english = 0 if not item.get("lang") or "EN" in item["lang"] else 1
    return (english, kind, item.get("bytes") or 0)


def installable(detail: dict) -> list[dict]:
    files = [
        item
        for item in detail.get("files") or []
        if item.get("group") == "main" and item["name"].lower().endswith(ARCHIVE_SUFFIXES)
    ]
    return sorted(files, key=file_rank)


def _extract_windows_platform(page: str) -> str:
    """Extract the Windows download block whether it uses <section> or <details>."""
    start = re.search(
        r'<(section|details)\b[^>]*class="[^"]*\bgame-platform\b[^"]*"[^>]*data-platform="windows"[^>]*>',
        page,
        re.I,
    )
    if not start:
        start = re.search(
            r'<(section|details)\b[^>]*data-platform="windows"[^>]*class="[^"]*\bgame-platform\b[^"]*"[^>]*>',
            page,
            re.I,
        )
    if not start:
        return ""
    tag = start.group(1).lower()
    pos = start.end()
    depth = 1
    token_re = re.compile(rf"<(/?){tag}\b[^>]*>", re.I)
    for token in token_re.finditer(page, pos):
        if token.group(1):
            depth -= 1
            if depth == 0:
                return page[pos : token.start()]
        else:
            depth += 1
    return page[pos:]


def parse_game_page(page: str) -> dict:
    title = ""
    match = re.search(r"<h1[^>]*>(.*?)</h1>", page, re.S)
    if match:
        title = strip_tags(match.group(1))

    about = []
    match = re.search(r"<h2[^>]*>\s*About [^<]*</h2>(.*?)<h2", page, re.S)
    if match:
        about = [strip_tags(part) for part in re.findall(r"<p[^>]*>(.*?)</p>", match.group(1), re.S)]
        about = [part for part in about if part]
        if not about:
            about = [strip_tags(match.group(1))]

    shots = list(dict.fromkeys(re.findall(r'class="game-screenshot" href="([^"]+)"', page)))
    windows_shots = [shot for shot in shots if "_win_" in shot]

    info = {}
    for label, key in (("Genres", "genres"), ("Publishers", "publisher"), ("Developers", "developer"), ("Released", "year")):
        found = re.search(label + r"</[^>]+>(.*?)</(?:div|dd|li)>", page, re.S)
        if found:
            info[key] = strip_tags(found.group(1))

    cover = ""
    match = re.search(r'<meta property="og:image" content="([^"]+)"', page)
    if match:
        cover = match.group(1)

    files = []
    section_html = _extract_windows_platform(page)
    if section_html:
        for group in re.finditer(r'<div class="game-filegroup game-filegroup-(\w+)">(.*?)</ul></div>', section_html, re.S):
            kind = group.group(1)
            heading = re.search(r'<h4 class="game-filegroup-title">([^<]*)</h4>', group.group(2))
            for item in re.finditer(
                r'<li class="game-file game-file-(\w+)"><a class="game-file-link" href="([^"]+)">.*?'
                r'<span class="game-file-name">([^<]+)</span></a>'
                r'<span class="game-file-meta">((?:<span[^>]*>[^<]*</span>)*)</span>'
                r'(?:<span class="game-file-size">([^<]+)</span>)?</li>'
                r'(\s*<li class="game-file-extras">(.*?)</details></li>)?',
                group.group(2),
                re.S,
            ):
                badges = re.findall(r'<span class="game-badge([^"]*)">([^<]+)</span>', item.group(4))
                steps = []
                body = re.search(r'ogd-instructions-body">(.*?)</div>', item.group(7) or "", re.S)
                if body:
                    steps = [strip_tags(step) for step in re.findall(r"<(?:li|p)[^>]*>(.*?)</(?:li|p)>", body.group(1), re.S)]
                    steps = [step for step in steps if step]
                size = (item.group(5) or "").strip()
                files.append(
                    {
                        "group": kind,
                        "groupTitle": html.unescape(heading.group(1)) if heading else "",
                        "type": item.group(1),
                        "url": item.group(2),
                        "name": html.unescape(item.group(3)).strip(),
                        "lang": [text for cls, text in badges if "lang" in cls],
                        "badges": [text for cls, text in badges if "lang" not in cls],
                        "size": size,
                        "bytes": size_bytes(size),
                        "instructions": steps,
                    }
                )
    purchase = "game-filegroup-purchase" in page and not any(item["group"] == "main" for item in files)
    detail = {
        "title": title,
        "about": about,
        "screenshots": windows_shots or shots,
        "cover": cover,
        "files": files,
        "purchase": purchase,
    }
    detail.update(info)
    best = installable(detail)
    detail["size"] = best[0]["size"] if best else ""
    detail["bytes"] = best[0]["bytes"] if best else 0
    return detail


def search_title(title: str) -> dict | None:
    """Find the catalog game for a library title, for its About text and screenshots."""
    wanted = re.sub(r"[^a-z0-9]+", " ", title.lower()).strip()
    if not wanted:
        return None
    best = None
    for entry in load_catalog():
        name = re.sub(r"[^a-z0-9]+", " ", entry["title"].lower()).strip()
        if name == wanted:
            return entry
        if best is None and (name.startswith(wanted) or wanted.startswith(name)) and abs(len(name) - len(wanted)) < 6:
            best = entry
    if best:
        return best
    try:
        data, _ = fetch_json(
            f"{SITE}/wp-json/wp/v2/game?platform={WINDOWS_PLATFORM}&per_page=5&_fields=slug,link,title,yoast_head_json.og_image&search="
            + urllib.parse.quote(title)
        )
    except (OSError, urllib.error.URLError, ValueError, TimeoutError):
        return None
    for game in data:
        name = re.sub(r"[^a-z0-9]+", " ", html.unescape(game["title"]["rendered"]).lower()).strip()
        if name == wanted or name.startswith(wanted) or wanted.startswith(name):
            images = (game.get("yoast_head_json") or {}).get("og_image") or [{}]
            return {
                "slug": game["slug"],
                "title": html.unescape(game["title"]["rendered"]),
                "url": game["link"],
                "cover": images[0].get("url", "") if images else "",
            }
    return None


# ---------------------------------------------------------------- downloads


class Job:
    def __init__(self, slug: str):
        self.path = JOB_DIR / f"{slug}.json"
        existing = read_json(self.path, {})
        self.data = existing if isinstance(existing, dict) else {}
        self.data["slug"] = slug

    def set(self, **values) -> None:
        self.data.update(values)
        self.data["updated"] = time.time()
        write_json(self.path, self.data)


def load_jobs() -> list[dict]:
    jobs = []
    if not JOB_DIR.is_dir():
        return jobs
    for path in sorted(JOB_DIR.glob("*.json")):
        job = read_json(path, None)
        if not isinstance(job, dict):
            continue
        if job.get("state") in ACTIVE_JOB_STATES and job.get("state") != "queued" and not alive(job.get("pid")):
            job["state"] = "error"
            job["message"] = "The download stopped. Press Install to resume it."
            write_json(path, job)
        if job.get("state") == "queued" and time.time() - float(job.get("updated") or 0) > 60:
            job["state"] = "error"
            job["message"] = "The download never started. Press Install again."
            write_json(path, job)
        jobs.append(job)
    return jobs


def mirror_links(file_url: str) -> dict:
    low = (file_url or "").lower()
    if "pixeldrain.com/" in low:
        return {"pixeldrain": file_url}
    if "mediafire.com/" in low:
        return {"mediafire": file_url}
    if "mega.nz/" in low or "mega.co.nz/" in low:
        return {"mega": file_url}
    page = fetch_text(file_url)
    links = {}
    match = re.search(r'href="(https?://(?:www\.)?mediafire\.com/[^"]+)"', page)
    if match:
        links["mediafire"] = html.unescape(match.group(1))
    match = re.search(r'href="(https?://mega\.(?:co\.)?nz/[^"]+)"', page)
    if match:
        links["mega"] = html.unescape(match.group(1))
    return links


def pixeldrain_id(url: str) -> str:
    match = re.search(r"pixeldrain\.com/(?:u|file|api/file)/([A-Za-z0-9_-]+)", url or "")
    if not match:
        raise InstallError("Could not read the Pixeldrain link.")
    return match.group(1)


def pixeldrain_info(url: str) -> dict:
    fid = pixeldrain_id(url)
    last_exc: Exception | None = None
    info = None
    for _ in range(3):
        try:
            info, _ = fetch_json(f"https://pixeldrain.com/api/file/{fid}/info")
            break
        except (OSError, urllib.error.URLError, ValueError, TimeoutError) as exc:
            last_exc = exc
            time.sleep(1.5)
    if info is None:
        raise InstallError(f"Pixeldrain check failed: {last_exc}")
    if not isinstance(info, dict) or not info.get("can_download", True):
        msg = info.get("availability_message") if isinstance(info, dict) else ""
        raise InstallError(msg or "Pixeldrain file is unavailable.")
    return {
        "id": fid,
        "name": str(info.get("name") or f"{fid}.rar"),
        "size": int(info.get("size") or 0),
        "url": f"https://pixeldrain.com/api/file/{fid}",
    }


def pixeldrain_direct(url: str) -> str:
    return pixeldrain_info(url)["url"]


def mediafire_direct(url: str) -> str:
    if "/folder/" in url:
        raise InstallError("This download is a MediaFire folder, which the installer does not handle yet.")
    page = fetch_text(url)
    match = re.search(r'href="(https://download\d+\.mediafire\.com/[^"]+)"', page)
    if match:
        return html.unescape(match.group(1))
    match = re.search(r'data-scrambled-url="([^"]+)"', page)
    if match:
        return base64.b64decode(match.group(1)).decode()
    raise InstallError("MediaFire did not give a download link. The file may have been taken down.")


def _mega_parse(url: str) -> tuple[str, str]:
    if "/folder/" in url or "#F!" in url:
        raise InstallError("This download is a MEGA folder, which the installer does not handle yet.")
    match = re.search(r"(?:#!|/file/)([A-Za-z0-9_-]+)[#!]([A-Za-z0-9_-]+)", url)
    if not match:
        raise InstallError("Could not read the MEGA link.")
    return match.group(1), match.group(2)


def _mega_key_iv(key_str: str) -> tuple[bytes, bytes]:
    raw = base64.urlsafe_b64decode(key_str + "=" * (-len(key_str) % 4))
    if len(raw) >= 32:
        k = [int.from_bytes(raw[i : i + 4], "big") for i in range(0, 32, 4)]
        aes_key = b"".join((k[i] ^ k[i + 4]).to_bytes(4, "big") for i in range(4))
        return aes_key, raw[16:24]
    if len(raw) >= 16:
        return raw[:16], b"\x00" * 8
    raise InstallError("The MEGA decryption key is invalid.")


def _mega_info(url: str) -> dict:
    file_id, key_str = _mega_parse(url)
    aes_key, iv_prefix = _mega_key_iv(key_str)
    req = urllib.request.Request(
        "https://g.api.mega.co.nz/cs",
        data=json.dumps([{"a": "g", "g": 1, "p": file_id}]).encode(),
        headers={"Content-Type": "application/json", "User-Agent": USER_AGENT},
    )
    with urllib.request.urlopen(req, timeout=20) as response:
        payload = json.load(response)
    item = payload[0] if isinstance(payload, list) and payload else payload
    if isinstance(item, int) or not isinstance(item, dict) or not item.get("g"):
        code = item if isinstance(item, int) else item.get("e") if isinstance(item, dict) else None
        if code in (-9, -11, -16):
            raise InstallError("MEGA reported that this file is unavailable or removed.")
        raise InstallError(f"MEGA did not provide a download URL (error {code}).")
    return {"url": str(item["g"]), "size": int(item.get("s") or 0), "key": aes_key, "iv_prefix": iv_prefix}


def _stream_download(
    resolve_info,
    destination: Path,
    job: Job | None,
    expected: int = 0,
    decrypt_factory=None,
) -> None:
    destination.parent.mkdir(parents=True, exist_ok=True)
    partial = destination.with_name(destination.name + ".part")
    last_error: Exception | None = None
    for _attempt in range(6):
        have = partial.stat().st_size if partial.exists() else 0
        try:
            info = resolve_info()
            url = info["url"]
            size_hint = info.get("size") or expected
            headers = {"User-Agent": USER_AGENT}
            if have:
                headers["Range"] = f"bytes={have}-"
            with urllib.request.urlopen(urllib.request.Request(url, headers=headers), timeout=60) as response:
                if "text/html" in (response.headers.get("Content-Type") or ""):
                    raise InstallError("The mirror sent a web page instead of the file.")
                if have and response.status != 206:
                    have = 0
                length = int(response.headers.get("Content-Length") or 0)
                total = have + length if length else size_hint
                free = shutil.disk_usage(destination.parent).free
                if total and free < (total - have) + total * 2:
                    raise InstallError(f"Not enough disk space. The game needs about {human_size(total * 3)} free.")

                # Fast pipelined multi-connection Range download for non-encrypted large files
                accepts_ranges = "bytes" in (response.headers.get("Accept-Ranges") or "").lower() or response.status == 206
                if decrypt_factory is None and accepts_ranges and total and (total - have) > 8 * 1024 * 1024:
                    response.close()
                    try:
                        _parallel_range_download(url, partial, have, total, job)
                        if partial.stat().st_size >= total:
                            partial.replace(destination)
                            if job is not None:
                                job.set(received=destination.stat().st_size, total=destination.stat().st_size, speed=0)
                            return
                    except InstallError:
                        # Fall back to single-stream download if host throttles parallel Range requests
                        pass
                    last_error = InstallError("The download was cut short.")
                    continue

                decrypt = decrypt_factory(info, have) if decrypt_factory else None
                received = have
                speed = 0.0
                mark_time, mark_bytes = time.time(), received
                with partial.open("ab" if have else "wb") as handle:
                    while True:
                        chunk = response.read(1 << 20)
                        if not chunk:
                            break
                        if decrypt is not None:
                            chunk = decrypt(chunk)
                        handle.write(chunk)
                        received += len(chunk)
                        now = time.time()
                        if now - mark_time >= 0.7:
                            current = (received - mark_bytes) / (now - mark_time)
                            speed = current if speed == 0 else speed * 0.6 + current * 0.4
                            mark_time, mark_bytes = now, received
                            if job is not None:
                                job.set(state="downloading", received=received, total=total, speed=speed)
            if total and partial.stat().st_size < total:
                last_error = InstallError("The download was cut short.")
                continue
            partial.replace(destination)
            if job is not None:
                job.set(received=destination.stat().st_size, total=destination.stat().st_size, speed=0)
            return
        except InstallError:
            raise
        except (OSError, urllib.error.URLError, TimeoutError, ValueError) as exc:
            last_error = exc
            time.sleep(3)
    raise InstallError(f"Download failed: {last_error}")


def _parallel_range_download(url: str, partial: Path, start_offset: int, total: int, job: Job | None) -> None:
    """Download in pipelined 2 MB chunks across 3 parallel HTTP Range workers."""
    chunk_size = 2 * 1024 * 1024
    ranges = []
    pos = start_offset
    while pos < total:
        end = min(total - 1, pos + chunk_size - 1)
        ranges.append((pos, end))
        pos = end + 1

    def fetch_chunk(bounds: tuple[int, int]) -> bytes:
        s, e = bounds
        for _ in range(4):
            try:
                req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT, "Range": f"bytes={s}-{e}"})
                with urllib.request.urlopen(req, timeout=45) as resp:
                    return resp.read()
            except (OSError, urllib.error.URLError, TimeoutError):
                time.sleep(1.5)
        raise InstallError(f"Chunk {s}-{e} failed")

    received = start_offset
    speed = 0.0
    mark_time, mark_bytes = time.time(), received
    with partial.open("ab" if start_offset else "wb") as handle:
        with ThreadPoolExecutor(max_workers=3) as pool:
            for data in pool.map(fetch_chunk, ranges):
                handle.write(data)
                received += len(data)
                now = time.time()
                if now - mark_time >= 0.7:
                    current = (received - mark_bytes) / (now - mark_time)
                    speed = current if speed == 0 else speed * 0.6 + current * 0.4
                    mark_time, mark_bytes = now, received
                    if job is not None:
                        job.set(state="downloading", received=received, total=total, speed=speed)


def download(resolve, destination: Path, job: Job | None, expected: int = 0) -> None:
    _stream_download(lambda: {"url": resolve(), "size": expected}, destination, job, expected)


def mega_download(url: str, destination: Path, job: Job | None, expected: int = 0) -> None:
    try:
        from cryptography.hazmat.primitives.ciphers import Cipher, algorithms, modes
    except ImportError as exc:
        raise InstallError(f"MEGA decryption requires python-cryptography: {exc}")

    def make_decrypt(info: dict, offset: int):
        counter_iv = info["iv_prefix"] + (offset // 16).to_bytes(8, "big")
        decryptor = Cipher(algorithms.AES(info["key"]), modes.CTR(counter_iv)).decryptor()
        skip = offset % 16
        if skip:
            decryptor.update(b"\x00" * skip)
        return decryptor.update

    _stream_download(lambda: _mega_info(url), destination, job, expected, decrypt_factory=make_decrypt)


def extract(archive: Path, target: Path, job: Job | None) -> Path:
    staging = target.parent / f".{target.name}.unpack"
    shutil.rmtree(staging, ignore_errors=True)
    staging.mkdir(parents=True)
    listing = subprocess.run(["bsdtar", "-tf", str(archive)], capture_output=True, text=True)
    total = max(1, len(listing.stdout.splitlines()))
    process = subprocess.Popen(
        ["bsdtar", "-xvf", str(archive), "-C", str(staging)],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.PIPE,
        text=True,
    )
    done = 0
    last = 0.0
    tail: list[str] = []
    assert process.stderr is not None
    for line in process.stderr:
        if line.startswith("x "):
            done += 1
        else:
            tail = (tail + [line.strip()])[-3:]
        now = time.time()
        if job is not None and now - last > 0.5:
            job.set(state="installing", progress=min(0.99, done / total), message="Unpacking")
            last = now
    if process.wait() != 0:
        shutil.rmtree(staging, ignore_errors=True)
        raise InstallError("Could not unpack the download: " + (" ".join(tail) or "bsdtar failed"))
    root = staging
    entries = list(root.iterdir())
    while len(entries) == 1 and entries[0].is_dir():
        root = entries[0]
        entries = list(root.iterdir())
    final = target
    number = 2
    while final.exists():
        final = target.with_name(f"{target.name} ({number})")
        number += 1
    root.rename(final)
    shutil.rmtree(staging, ignore_errors=True)
    return final


def unpack_disc(folder: Path) -> Path | None:
    for image in sorted(folder.rglob("*.iso")):
        disc = folder / "Disc"
        disc.mkdir(exist_ok=True)
        if subprocess.run(["bsdtar", "-xf", str(image), "-C", str(disc)], capture_output=True).returncode == 0:
            return disc
    return None


def named_exes(steps: list[str]) -> list[str]:
    names = []
    for step in steps:
        names += re.findall(r'["“]([^"“”]+?\.exe)["”]', step, re.I)
        names += re.findall(r"\b([\w\-.]+\.exe)\b", step, re.I)
    return [Path(name.replace("\\", "/")).name.lower() for name in names]


def find_exe(folder: Path, steps: list[str]) -> tuple[str, Path | None]:
    exes = [path for path in folder.rglob("*") if path.suffix.lower() == ".exe" and path.is_file()]

    def in_skip_dir(path: Path) -> bool:
        try:
            parts = {part.lower() for part in path.relative_to(folder).parent.parts}
        except ValueError:
            parts = set()
        return bool(parts & SKIP_DIRS)

    def is_disc_dir(directory: Path) -> bool:
        return (
            directory.name.lower() in ("disc", "setup")
            or any(
                (directory / marker).is_file()
                for marker in ("autorun.inf", "data1.bin", "data1.cab", "setup.exe", "install.zip", "fg-01.bin")
            )
            or any(directory.glob("setup*.exe"))
        )

    setups = [
        path
        for path in exes
        if not in_skip_dir(path) and re.fullmatch(r"(setup|install|autorun)[\w\-]*\.exe", path.name, re.I)
    ]
    is_disc_root = is_disc_dir(folder) or any(is_disc_dir(path.parent) for path in setups)
    if is_disc_root and setups:
        setups.sort(key=lambda path: (len(path.relative_to(folder).parts), path.name.lower() not in ("setup.exe", "autorun.exe")))
        return "setup", setups[0]

    wanted = named_exes(steps)
    for name in wanted:
        if SKIP_EXE.search(Path(name).stem):
            continue
        for path in exes:
            if path.name.lower() == name and not in_skip_dir(path):
                return "game", path

    games = [
        path
        for path in exes
        if not in_skip_dir(path) and not SKIP_EXE.search(path.stem) and path.stat().st_size > 150_000
    ]
    if games:
        games.sort(key=lambda path: ("launcher" in path.stem.lower(), len(path.relative_to(folder).parts) > 3, -path.stat().st_size))
        return "game", games[0]
    if setups:
        setups.sort(key=lambda path: (len(path.relative_to(folder).parts), path.name.lower() != "setup.exe"))
        return "setup", setups[0]
    return "none", None


# ---------------------------------------------------------------- DLL checks


def pe_imports(path: Path) -> tuple[str, set[str]]:
    """Return the machine type and the DLL names a Windows binary imports."""
    try:
        with path.open("rb") as handle:
            data = handle.read(64 * 1024 * 1024)
    except OSError:
        return "", set()
    if data[:2] != b"MZ" or len(data) < 0x40:
        return "", set()
    pe = struct.unpack_from("<I", data, 0x3C)[0]
    if data[pe : pe + 4] != b"PE\0\0":
        return "", set()
    machine_id, sections_count = struct.unpack_from("<HH", data, pe + 4)
    optional_size = struct.unpack_from("<H", data, pe + 20)[0]
    optional = pe + 24
    magic = struct.unpack_from("<H", data, optional)[0]
    wide = magic == 0x20B
    image_base = struct.unpack_from("<Q" if wide else "<I", data, optional + (24 if wide else 28))[0]
    directories = optional + (112 if wide else 96)
    machine = "x64" if machine_id == 0x8664 else "x86"
    sections = []
    table = optional + optional_size
    for index in range(sections_count):
        virtual_size, address, raw_size, raw_pointer = struct.unpack_from("<IIII", data, table + index * 40 + 8)
        sections.append((address, max(virtual_size, raw_size), raw_pointer))

    def offset(rva: int) -> int | None:
        for address, size, raw in sections:
            if address <= rva < address + size:
                return rva - address + raw
        return None

    def name_at(rva: int) -> str | None:
        place = offset(rva)
        if place is None or place >= len(data):
            return None
        end = data.find(b"\0", place, place + 260)
        return data[place:end].decode("latin-1").lower() if end > place else None

    names: set[str] = set()
    import_rva = struct.unpack_from("<I", data, directories + 8)[0]
    place = offset(import_rva) if import_rva else None
    while place is not None and place + 20 <= len(data):
        name_rva = struct.unpack_from("<I", data, place + 12)[0]
        if not name_rva:
            break
        name = name_at(name_rva)
        if name:
            names.add(name)
        place += 20
    delay_rva = struct.unpack_from("<I", data, directories + 13 * 8)[0] if optional_size > 13 * 8 + 96 else 0
    place = offset(delay_rva) if delay_rva else None
    while place is not None and place + 32 <= len(data):
        attributes, name_rva = struct.unpack_from("<II", data, place)
        if not name_rva:
            break
        if not attributes & 1 and name_rva > image_base:
            name_rva -= image_base
        name = name_at(name_rva)
        if name:
            names.add(name)
        place += 32
    return machine, names


def builtin_dlls(proton: Path | None, machine: str) -> set[str]:
    if proton is None:
        return set()
    lib = proton.parent / "files" / "lib"
    folders = [lib / "wine" / ("x86_64-windows" if machine == "x64" else "i386-windows")]
    folders.append(lib / "wine" / "dxvk" / ("x86_64-windows" if machine == "x64" else "i386-windows"))
    names: set[str] = set()
    for folder in folders:
        if folder.is_dir():
            names.update(child.name.lower() for child in folder.iterdir())
    return names


def loaded_by_name(path: Path) -> set[str]:
    """DirectX helpers a game opens with LoadLibrary, which the import table does not show."""
    try:
        with path.open("rb") as handle:
            data = handle.read(64 * 1024 * 1024)
    except OSError:
        return set()
    found = set()
    for raw in re.findall(rb"(d3dx9_\d\d|d3dx10_\d\d|xinput1_\d|x3daudio1_\d)\.dll", data.lower()):
        found.add(raw.decode().lower() + ".dll")
    return found


def needed_dlls(exe: Path) -> tuple[str, set[str], dict[str, Path]]:
    """Walk the exe and the DLLs beside it. Return machine, external imports, local DLLs."""
    local = {}
    try:
        for child in exe.parent.iterdir():
            if child.suffix.lower() == ".dll":
                local[child.name.lower()] = child
    except OSError:
        pass
    machine, imports = pe_imports(exe)
    seen: set[str] = set()
    external: set[str] = set()
    queue = list(imports) + sorted(loaded_by_name(exe))
    while queue:
        name = queue.pop()
        if name in seen:
            continue
        seen.add(name)
        if name in local:
            for dep in pe_imports(local[name])[1]:
                # binkw32.dll embeds an optional mss32.dll reference even when using DirectSound.
                if name == "binkw32.dll" and dep == "mss32.dll" and dep not in imports:
                    continue
                queue.append(dep)
            queue.extend(loaded_by_name(local[name]))
        else:
            external.add(name)
    return machine or "x86", external, local


def from_redist(name: str) -> bool:
    stem = name.lower().removesuffix(".dll")
    return any(re.fullmatch(pattern, stem) for pattern in REDIST_NAMES)


def _directx_cab() -> Path:
    cab = REDIST_DIR / "directx.cab"
    if cab.is_file():
        return cab
    REDIST_DIR.mkdir(parents=True, exist_ok=True)
    installer = REDIST_DIR / "directx_Jun2010_redist.exe"
    if not installer.is_file():
        download(lambda: DIRECTX_URL, installer, None)
    data = installer.read_bytes()
    start = 0
    while True:
        place = data.find(b"MSCF", start)
        if place < 0:
            break
        start = place + 4
        candidate = REDIST_DIR / "probe.cab"
        candidate.write_bytes(data[place:])
        listing = subprocess.run(["bsdtar", "-tf", str(candidate)], capture_output=True, text=True)
        if "_x86.cab" in listing.stdout:
            candidate.replace(cab)
            installer.unlink(missing_ok=True)
            return cab
    candidate = REDIST_DIR / "probe.cab"
    candidate.unlink(missing_ok=True)
    raise InstallError("The DirectX package did not contain the expected files.")


def redist_dll(name: str, machine: str = "x86") -> Path | None:
    name = name.lower()
    arch = "x64" if machine == "x64" else "x86"
    cached = REDIST_DIR / arch / name
    if cached.is_file():
        return cached
    if not from_redist(name):
        return None
    cab = _directx_cab()
    listing = subprocess.run(["bsdtar", "-tf", str(cab)], capture_output=True, text=True).stdout.splitlines()
    stem = name.removesuffix(".dll")
    family = re.sub(r"[\d_]+$", "", stem)
    inner = [item for item in listing if item.lower().endswith(f"_{arch}.cab") and stem in item.lower()]
    inner += [item for item in reversed(listing) if item.lower().endswith(f"_{arch}.cab") and family in item.lower() and item not in inner]
    work = REDIST_DIR / "work"
    for item in inner:
        shutil.rmtree(work, ignore_errors=True)
        work.mkdir(parents=True)
        subprocess.run(["bsdtar", "-xf", str(cab), "-C", str(work), item], capture_output=True)
        subprocess.run(["bsdtar", "-xf", str(work / item), "-C", str(work)], capture_output=True)
        for child in work.iterdir():
            if child.name.lower() == name:
                cached.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(child, cached)
                shutil.rmtree(work, ignore_errors=True)
                return cached
    shutil.rmtree(work, ignore_errors=True)
    return None


LOG_HINTS = (
    (re.compile(r"Library (\S+?\.dll) \(which is needed by", re.I), "missing"),
    (re.compile(r"DXVK: .*(failed|Failed to create)", re.I), "dxvk"),
    (re.compile(r"err:vulkan|vkCreateInstance failed|Failed to load Vulkan", re.I), "vulkan"),
    (re.compile(r"fixme:d3dx:.*(stub|not implemented)", re.I), "d3dx"),
    (re.compile(r"Unhandled (page fault|exception)", re.I), "crash"),
)


def log_findings(text: str) -> dict:
    found: dict[str, set[str]] = {"missing": set(), "dxvk": set(), "vulkan": set(), "d3dx": set(), "crash": set()}
    for line in text.splitlines():
        for pattern, kind in LOG_HINTS:
            match = pattern.search(line)
            if match:
                found[kind].add(match.group(1).lower() if kind == "missing" else line.strip()[:200])
    return {key: sorted(value) for key, value in found.items()}
