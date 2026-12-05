#!/usr/bin/env python3
"""Apsara Assistant for Game Manager: RAG + Scoped Tools + Gemini 4 Hydrogen + 3.1 Flash Live."""

from __future__ import annotations

import base64
import hashlib
import json
import math
import os
import re
import shutil
import socket
import ssl
import struct
import subprocess
import sys
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

sys.dont_write_bytecode = True
APP_DIR = Path(__file__).resolve().parent
sys.path.insert(0, str(APP_DIR))

import game_manager  # noqa: E402
import store  # noqa: E402

CONFIG_DIR = game_manager.CONFIG_DIR
APSARA_STATE_PATH = CONFIG_DIR / "apsara_voice.json"
APSARA_RAG_PATH = CONFIG_DIR / "apsara_rag.json"
APSARA_RESUMPTION_PATH = CONFIG_DIR / "apsara_resumption.json"

AVAILABLE_MODELS = [
    {"id": "gemini-4-hydrogen", "label": "4 Hydrogen", "note": "Default reasoning & tools"},
    {"id": "gemini-4-neon", "label": "4 Neon", "note": "Fast frontier reasoning"},
    {"id": "gemini-3.8-flash", "label": "3.8 Flash", "note": "Low-latency tool calling"},
    {"id": "gemini-2.5-flash", "label": "2.5 Flash", "note": "Classic fast model"},
]
DEFAULT_MODEL = "gemini-4-hydrogen"
LIVE_VOICE_MODEL = "gemini-4-live"
VOICE_MODELS = [
    {"id": "gemini-4-live", "label": "4 Live", "note": "Default Gemini 4 Live voice"},
    {"id": "gemini-3.1-flash-live-preview", "label": "3.1 Live", "note": "Backup 3.1 Flash Live voice"},
    {"id": "gemini-3.8-live", "label": "3.8 Live", "note": "3.8 Live voice"},
]

SYSTEM_PROMPT = (
    "You are Apsara, the built-in AI Gaming Assistant inside Shubharthak's Game Manager on Omarchy Linux.\n"
    "You know everything about Game Manager's architecture, Proton/Wine setup, Hyprland fullscreen scaling, "
    "DirectX DLL doctor, ApunKaGames/OldGamesDownload store, and game logs.\n\n"
    "STRICT SCOPE RULES:\n"
    "- You ONLY help with Game Manager functionality and game issues: diagnosing crashes, reading logs, "
    "fixing missing DLLs, tuning resolution/fullscreen/GPU/monitor/WineD3D/mouse-warp settings, "
    "testing/launching/pausing/resuming/stopping games, searching/installing games, and navigating Game Manager's UI.\n"
    "- You MUST NOT modify, edit, or customize Game Manager's own source code or plugin files. "
    "If asked to change Game Manager's code or UI itself, politely explain that you only operate Game Manager's features and game fixes.\n"
    "- Be concise, practical, and proactive: use your tools to inspect logs, run doctor, and fix issues directly instead of guessing."
)


# ---------------------------------------------------------------- RAG over repo & logs


def _tokenize(text: str) -> list[str]:
    return re.findall(r"[a-z0-9_]+", (text or "").lower())


def _chunk_text(source: str, text: str, max_chars: int = 1400) -> list[dict]:
    chunks = []
    lines = text.splitlines()
    buf: list[str] = []
    size = 0
    start_line = 1
    for idx, line in enumerate(lines, 1):
        buf.append(line)
        size += len(line) + 1
        if size >= max_chars:
            chunks.append({"source": source, "lines": f"{start_line}-{idx}", "text": "\n".join(buf)})
            buf = []
            size = 0
            start_line = idx + 1
    if buf:
        chunks.append({"source": source, "lines": f"{start_line}-{len(lines)}", "text": "\n".join(buf)})
    return chunks


def build_rag_chunks() -> list[dict]:
    chunks: list[dict] = []
    for name in ("README.md", "manifest.json", "store.py", "game_manager.py"):
        path = APP_DIR / name
        if path.is_file():
            try:
                chunks.extend(_chunk_text(name, path.read_text(errors="replace")))
            except OSError:
                pass
    # Summarize QML UI structure without bloating context
    qml = APP_DIR / "GameManager.qml"
    if qml.is_file():
        try:
            text = qml.read_text(errors="replace")
            headers = [
                f"L{i}: {line.strip()}"
                for i, line in enumerate(text.splitlines(), 1)
                if re.search(r"^\s*(function |SettingCard|NavPill|TabLabel|// ---)", line)
            ]
            chunks.extend(_chunk_text("GameManager.qml (UI map)", "\n".join(headers)))
        except OSError:
            pass
    # Include current library summary & recent activity
    lib = game_manager.load_library()
    games_summary = [
        {
            "id": g.get("id"),
            "name": g.get("name"),
            "exe": g.get("exe"),
            "fullscreen": g.get("fullscreen"),
            "resolution": g.get("resolution"),
            "gpu": g.get("gpu"),
            "monitor": g.get("monitor"),
            "wined3d": g.get("wined3d", False),
            "dllOverrides": g.get("dllOverrides", ""),
            "installing": bool(g.get("installing")),
            "problems": (g.get("health") or {}).get("problems") or [],
        }
        for g in lib.get("games") or []
    ]
    chunks.append({"source": "library.json", "lines": "live", "text": json.dumps(games_summary, indent=1)})
    if game_manager.ACTIVITY_PATH.is_file():
        try:
            recent = game_manager.ACTIVITY_PATH.read_text(errors="replace").splitlines()[-35:]
            chunks.append({"source": "activity.log", "lines": "recent", "text": "\n".join(recent)})
        except OSError:
            pass
    return chunks


def retrieve_context(query: str, k: int = 5) -> list[dict]:
    chunks = build_rag_chunks()
    q_tokens = _tokenize(query)
    if not q_tokens:
        return chunks[:k]
    q_set = set(q_tokens)
    scored: list[tuple[float, dict]] = []
    for ch in chunks:
        tokens = _tokenize(ch["text"])
        if not tokens:
            continue
        t_set = set(tokens)
        overlap = len(q_set & t_set)
        if overlap == 0:
            continue
        tf = sum(tokens.count(t) for t in q_set)
        boost = 1.5 if ch["source"] in ("README.md", "library.json", "activity.log") else 1.0
        score = (overlap * 2.0 + math.log1p(tf)) * boost / math.sqrt(len(tokens) + 20)
        scored.append((score, ch))
    scored.sort(key=lambda item: item[0], reverse=True)
    return [item[1] for item in scored[:k]]


# ---------------------------------------------------------------- Scoped Tools


def _api_call(cmd: str, payload: dict | None = None) -> dict:
    proc = subprocess.run(
        [sys.executable, str(APP_DIR / "game_manager.py"), "api", cmd, json.dumps(payload or {})],
        capture_output=True,
        text=True,
        timeout=60,
    )
    try:
        return json.loads(proc.stdout)
    except ValueError:
        return {"ok": False, "error": proc.stderr.strip() or proc.stdout.strip() or f"exit {proc.returncode}"}


def tool_list_library() -> dict:
    data = _api_call("get")
    games = [
        {
            "id": g.get("id"),
            "name": g.get("name"),
            "running": g.get("running"),
            "paused": g.get("paused"),
            "installing": g.get("installing"),
            "fullscreen": g.get("fullscreen"),
            "resolution": g.get("resolution"),
            "gpu": g.get("gpu"),
            "monitor": g.get("monitor"),
            "wined3d": g.get("wined3d", False),
            "dllOverrides": g.get("dllOverrides", ""),
            "problems": (g.get("health") or {}).get("problems") or [],
            "crash": (g.get("health") or {}).get("crash") or "",
        }
        for g in data.get("games") or []
    ]
    return {"ok": True, "games": games, "settings": data.get("settings"), "setup": data.get("setup")}


def tool_get_game_logs(game_id: str = "", kind: str = "launch", errors_only: bool = True, lines: int = 80) -> dict:
    return _api_call("logs", {"id": game_id, "kind": kind, "errors": errors_only, "lines": lines})


def tool_diagnose_and_fix_game(game_id: str, fix: bool = True) -> dict:
    return _api_call("doctor", {"id": game_id, "fix": fix})


def tool_update_game_settings(
    game_id: str,
    fullscreen: bool | None = None,
    resolution: str | None = None,
    gpu: str | None = None,
    monitor: str | None = None,
    wined3d: bool | None = None,
    dll_overrides: str | None = None,
) -> dict:
    payload: dict = {"id": game_id}
    if fullscreen is not None:
        payload["fullscreen"] = bool(fullscreen)
    if resolution is not None:
        payload["resolution"] = resolution
    if gpu is not None:
        payload["gpu"] = gpu
    if monitor is not None:
        payload["monitor"] = monitor
    if wined3d is not None:
        payload["wined3d"] = bool(wined3d)
    if dll_overrides is not None:
        payload["dllOverrides"] = dll_overrides
    return _api_call("update", payload)


def tool_control_game(action: str, game_id: str = "") -> dict:
    if action not in ("play", "stop", "kill", "restart", "pause", "resume", "status"):
        return {"ok": False, "error": f"Unsupported action: {action}"}
    return _api_call(action, {"id": game_id} if game_id else {})


def tool_search_or_install_game(query: str = "", install_slug: str = "") -> dict:
    if install_slug:
        return _api_call("install", {"slug": install_slug})
    return _api_call("store", {"query": query, "limit": 8})


def tool_navigate_ui(view: str = "", game_id: str = "", page: str = "", slug: str = "") -> dict:
    payload = {}
    if view:
        payload["view"] = view
    if game_id:
        payload["id"] = game_id
    if page:
        payload["page"] = page
    if slug:
        payload["slug"] = slug
    subprocess.Popen(
        ["omarchy-shell", "shell", "summon", "game.manager", json.dumps(payload)],
        start_new_session=True,
        stdin=subprocess.DEVNULL,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )
    return {"ok": True, "navigated": payload}


def tool_fix_mouse_warp(game_id: str, mode: str = "enable") -> dict:
    if mode not in ("enable", "disable", "force"):
        return {"ok": False, "error": "mode must be enable, disable, or force"}
    user_reg = game_manager.steam_root() / "steamapps" / "compatdata" / game_id / "pfx" / "user.reg"
    if not user_reg.is_file():
        return {"ok": False, "error": f"Wine prefix registry not found for {game_id}"}
    text = user_reg.read_text(errors="replace")
    if "[Software\\\\Wine\\\\DirectInput]" in text:
        updated, count = re.subn(
            r'(\[Software\\\\Wine\\\\DirectInput\][^\[]*?"MouseWarpOverride"=)"[^"]*"',
            rf'\g<1>"{mode}"',
            text,
            count=1,
            flags=re.S,
        )
        if count == 0:
            updated = text.replace("[Software\\\\Wine\\\\DirectInput]", f'[Software\\\\Wine\\\\DirectInput]\n"MouseWarpOverride"="{mode}"', 1)
    else:
        updated = text.rstrip() + f'\n\n[Software\\\\Wine\\\\DirectInput]\n"MouseWarpOverride"="{mode}"\n'
    user_reg.write_text(updated)
    return {"ok": True, "gameId": game_id, "MouseWarpOverride": mode}


TOOL_DECLARATIONS = [
    {
        "name": "list_library",
        "description": "List all installed games in Game Manager, their running/installing state, display settings, health problems, and system setup.",
        "parameters": {"type": "OBJECT", "properties": {}},
    },
    {
        "name": "get_game_logs",
        "description": "Read a game's launch/Proton/activity log to diagnose crashes, missing DLLs, or fullscreen/window errors.",
        "parameters": {
            "type": "OBJECT",
            "properties": {
                "game_id": {"type": "STRING", "description": "Game ID (e.g. nba-live-2003). Leave empty for activity log."},
                "kind": {"type": "STRING", "description": "launch, proton, or activity"},
                "errors_only": {"type": "BOOLEAN", "description": "Filter to problem lines"},
                "lines": {"type": "INTEGER", "description": "Max lines to return"},
            },
        },
    },
    {
        "name": "diagnose_and_fix_game",
        "description": "Run Game Manager doctor on a game to inspect and automatically fix missing DirectX/XInput/audio DLLs and overrides.",
        "parameters": {
            "type": "OBJECT",
            "properties": {
                "game_id": {"type": "STRING", "description": "Game ID"},
                "fix": {"type": "BOOLEAN", "description": "Apply automatic fixes (default true)"},
            },
            "required": ["game_id"],
        },
    },
    {
        "name": "update_game_settings",
        "description": "Update a game's display, resolution, GPU, monitor, WineD3D, or DLL overrides.",
        "parameters": {
            "type": "OBJECT",
            "properties": {
                "game_id": {"type": "STRING"},
                "fullscreen": {"type": "BOOLEAN"},
                "resolution": {"type": "STRING"},
                "gpu": {"type": "STRING"},
                "monitor": {"type": "STRING"},
                "wined3d": {"type": "BOOLEAN"},
                "dll_overrides": {"type": "STRING"},
            },
            "required": ["game_id"],
        },
    },
    {
        "name": "control_game",
        "description": "Play, pause, resume, stop, kill, restart, or check status of a game.",
        "parameters": {
            "type": "OBJECT",
            "properties": {
                "action": {"type": "STRING", "description": "play, pause, resume, stop, kill, restart, or status"},
                "game_id": {"type": "STRING", "description": "Game ID (optional for status)"},
            },
            "required": ["action"],
        },
    },
    {
        "name": "search_or_install_game",
        "description": "Search the Game Manager store catalog or install a game by its store slug.",
        "parameters": {
            "type": "OBJECT",
            "properties": {
                "query": {"type": "STRING", "description": "Search query for store"},
                "install_slug": {"type": "STRING", "description": "Store slug to install"},
            },
        },
    },
    {
        "name": "navigate_ui",
        "description": "Open or navigate Game Manager UI to a view (home, library, store, downloads, settings), game, or log tab.",
        "parameters": {
            "type": "OBJECT",
            "properties": {
                "view": {"type": "STRING"},
                "game_id": {"type": "STRING"},
                "page": {"type": "STRING"},
                "slug": {"type": "STRING"},
            },
        },
    },
    {
        "name": "fix_mouse_warp",
        "description": "Fix mouse cursor flickering or locking in a game's Wine DirectInput registry (enable, disable, force).",
        "parameters": {
            "type": "OBJECT",
            "properties": {
                "game_id": {"type": "STRING"},
                "mode": {"type": "STRING", "description": "enable (recommended), disable, or force"},
            },
            "required": ["game_id"],
        },
    },
]

TOOL_DISPATCH = {
    "list_library": lambda args: tool_list_library(),
    "get_game_logs": lambda args: tool_get_game_logs(**args),
    "diagnose_and_fix_game": lambda args: tool_diagnose_and_fix_game(**args),
    "update_game_settings": lambda args: tool_update_game_settings(**args),
    "control_game": lambda args: tool_control_game(**args),
    "search_or_install_game": lambda args: tool_search_or_install_game(**args),
    "navigate_ui": lambda args: tool_navigate_ui(**args),
    "fix_mouse_warp": lambda args: tool_fix_mouse_warp(**args),
}


def ask(prompt: str, model: str = DEFAULT_MODEL, history: list[dict] | None = None) -> dict:
    keys = game_manager.gemini_keys()
    if not keys:
        return {"ok": False, "error": "No Gemini API key configured."}
    valid_models = {m["id"] for m in AVAILABLE_MODELS}
    chosen_model = model if model in valid_models else DEFAULT_MODEL
    rag = retrieve_context(prompt, k=5)
    rag_text = "\n\n".join(f"[{c['source']} L{c['lines']}]\n{c['text']}" for c in rag)

    contents: list[dict] = []
    for turn in (history or [])[-8:]:
        role = "model" if turn.get("role") == "model" else "user"
        text = str(turn.get("text") or "").strip()
        if text:
            contents.append({"role": role, "parts": [{"text": text}]})
    contents.append(
        {
            "role": "user",
            "parts": [{"text": f"Relevant Game Manager context (RAG):\n{rag_text}\n\nUser request: {prompt}"}],
        }
    )

    tools_used: list[dict] = []
    for _step in range(6):
        body = json.dumps(
            {
                "systemInstruction": {"parts": [{"text": SYSTEM_PROMPT}]},
                "contents": contents,
                "tools": [{"functionDeclarations": TOOL_DECLARATIONS}],
                "generationConfig": {"temperature": 0.2},
            }
        ).encode()
        req = urllib.request.Request(
            f"https://generativelanguage.googleapis.com/v1beta/models/{chosen_model}:generateContent?key={keys[0]}",
            data=body,
            headers={"Content-Type": "application/json"},
        )
        try:
            with urllib.request.urlopen(req, timeout=45) as resp:
                payload = json.load(resp)
        except urllib.error.HTTPError as exc:
            err_body = exc.read().decode("utf-8", "replace")
            return {"ok": False, "error": f"Gemini API error ({exc.code}): {err_body[:300]}"}
        except (OSError, urllib.error.URLError, ValueError, TimeoutError) as exc:
            return {"ok": False, "error": f"Gemini request failed: {exc}"}

        cand = (payload.get("candidates") or [{}])[0]
        content = cand.get("content") or {}
        parts = content.get("parts") or []
        contents.append({"role": "model", "parts": parts})

        calls = [p["functionCall"] for p in parts if isinstance(p, dict) and "functionCall" in p]
        if not calls:
            reply_text = "\n".join(p.get("text", "") for p in parts if isinstance(p, dict) and p.get("text")).strip()
            return {
                "ok": True,
                "model": chosen_model,
                "reply": reply_text or "Done.",
                "toolsUsed": tools_used,
                "ragSources": [f"{c['source']}:{c['lines']}" for c in rag],
            }

        response_parts = []
        for call in calls:
            name = call.get("name", "")
            args = call.get("args") or {}
            fn = TOOL_DISPATCH.get(name)
            result = fn(args) if fn else {"ok": False, "error": f"Unknown tool {name}"}
            tools_used.append({"name": name, "args": args, "ok": bool(result.get("ok", True))})
            response_parts.append({"functionResponse": {"name": name, "response": {"result": result}}})
        contents.append({"role": "user", "parts": response_parts})

    return {"ok": True, "model": chosen_model, "reply": "Completed tool actions.", "toolsUsed": tools_used}


# ---------------------------------------------------------------- Gemini 3.1 Flash Live Voice Bot


def _write_voice_state(**fields) -> None:
    cur = store.read_json(APSARA_STATE_PATH, {})
    if not isinstance(cur, dict):
        cur = {}
    cur.update(fields)
    cur["updated"] = time.time()
    store.write_json(APSARA_STATE_PATH, cur)


class _SimpleWS:
    """Minimal stdlib TLS WebSocket client (RFC 6455) for Gemini Live API."""

    def __init__(self, url: str):
        parsed = urllib.parse.urlparse(url)
        host = parsed.hostname or ""
        port = parsed.port or 443
        path = parsed.path + (f"?{parsed.query}" if parsed.query else "")
        raw = socket.create_connection((host, port), timeout=15)
        ctx = ssl.create_default_context()
        self.sock = ctx.wrap_socket(raw, server_hostname=host)
        key = base64.b64encode(os.urandom(16)).decode()
        req = (
            f"GET {path} HTTP/1.1\r\n"
            f"Host: {host}\r\n"
            f"Upgrade: websocket\r\n"
            f"Connection: Upgrade\r\n"
            f"Sec-WebSocket-Key: {key}\r\n"
            f"Sec-WebSocket-Version: 13\r\n\r\n"
        )
        self.sock.sendall(req.encode())
        buf = b""
        while b"\r\n\r\n" not in buf:
            chunk = self.sock.recv(4096)
            if not chunk:
                raise RuntimeError("WebSocket handshake closed")
            buf += chunk
        status = buf.split(b"\r\n", 1)[0]
        if b"101" not in status:
            raise RuntimeError(f"WebSocket handshake failed: {status.decode('utf-8', 'replace')}")
        self._extra = buf.split(b"\r\n\r\n", 1)[1]
        self._lock = threading.Lock()

    def _recv_exact(self, n: int) -> bytes:
        out = bytearray()
        if self._extra:
            take = min(n, len(self._extra))
            out.extend(self._extra[:take])
            self._extra = self._extra[take:]
        while len(out) < n:
            chunk = self.sock.recv(n - len(out))
            if not chunk:
                raise EOFError("WebSocket closed")
            out.extend(chunk)
        return bytes(out)

    def send_text(self, text: str) -> None:
        data = text.encode("utf-8")
        mask = os.urandom(4)
        header = bytearray([0x81])
        length = len(data)
        if length < 126:
            header.append(0x80 | length)
        elif length < 65536:
            header.append(0x80 | 126)
            header.extend(struct.pack("!H", length))
        else:
            header.append(0x80 | 127)
            header.extend(struct.pack("!Q", length))
        header.extend(mask)
        masked = bytes(b ^ mask[i % 4] for i, b in enumerate(data))
        with self._lock:
            self.sock.sendall(bytes(header) + masked)

    def recv_message(self) -> str | None:
        chunks = bytearray()
        while True:
            b1, b2 = self._recv_exact(2)
            fin = (b1 & 0x80) != 0
            opcode = b1 & 0x0F
            masked = (b2 & 0x80) != 0
            length = b2 & 0x7F
            if length == 126:
                length = struct.unpack("!H", self._recv_exact(2))[0]
            elif length == 127:
                length = struct.unpack("!Q", self._recv_exact(8))[0]
            mask = self._recv_exact(4) if masked else b""
            payload = self._recv_exact(length)
            if masked:
                payload = bytes(b ^ mask[i % 4] for i, b in enumerate(payload))
            if opcode == 0x8:
                return None
            if opcode == 0x9:
                # pong
                with self._lock:
                    self.sock.sendall(b"\x8A\x80" + os.urandom(4))
                continue
            chunks.extend(payload)
            if fin:
                return chunks.decode("utf-8", "replace")

    def close(self) -> None:
        try:
            self.sock.close()
        except OSError:
            pass


def _ensure_echo_cancel() -> tuple[str | None, str | None]:
    """Ensure PipeWire/PulseAudio WebRTC echo-cancellation is loaded so webcam mics don't echo."""
    try:
        out = subprocess.check_output(["pactl", "list", "short", "sources"], text=True, timeout=3)
        if "echo-cancel-source" not in out:
            subprocess.run(
                ["pactl", "load-module", "module-echo-cancel", "aec_method=webrtc"],
                check=False,
                timeout=3,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
            out = subprocess.check_output(["pactl", "list", "short", "sources"], text=True, timeout=3)
        sinks = subprocess.check_output(["pactl", "list", "short", "sinks"], text=True, timeout=3)
        src = "echo-cancel-source" if "echo-cancel-source" in out else None
        snk = "echo-cancel-sink" if "echo-cancel-sink" in sinks else None
        return src, snk
    except (OSError, subprocess.SubprocessError):
        return None, None


def _capture_screen_b64() -> str | None:
    """Capture the focused monitor using grim for Gemini Live vision."""
    grim = shutil.which("grim")
    if not grim:
        return None
    output_name = ""
    try:
        mons = json.loads(subprocess.check_output(["hyprctl", "monitors", "-j"], text=True, timeout=3))
        focused = next((m for m in mons if m.get("focused")), mons[0] if mons else None)
        if focused and focused.get("name"):
            output_name = str(focused["name"])
    except (OSError, subprocess.SubprocessError, ValueError):
        pass
    tmp = CONFIG_DIR / "apsara_screen.png"
    cmd = [grim]
    if output_name:
        cmd += ["-o", output_name]
    cmd.append(str(tmp))
    try:
        subprocess.run(cmd, check=True, timeout=5, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        data = tmp.read_bytes()
        tmp.unlink(missing_ok=True)
        return base64.b64encode(data).decode()
    except (OSError, subprocess.SubprocessError):
        return None


def _load_resumption_handle() -> str:
    data = store.read_json(APSARA_RESUMPTION_PATH, {})
    if isinstance(data, dict) and data.get("handle") and time.time() - float(data.get("updated") or 0) < 900:
        return str(data["handle"])
    return ""


def _save_resumption_handle(handle: str) -> None:
    if handle:
        store.write_json(APSARA_RESUMPTION_PATH, {"handle": handle, "updated": time.time()})


def run_voice_session(reasoning_model: str = DEFAULT_MODEL, voice_model: str = LIVE_VOICE_MODEL) -> int:
    import shutil
    keys = game_manager.gemini_keys()
    if not keys:
        _write_voice_state(active=False, state="error", error="No Gemini API key found")
        return 1
    valid_voice = {v["id"] for v in VOICE_MODELS}
    chosen_voice = voice_model if voice_model in valid_voice else LIVE_VOICE_MODEL
    ws_url = (
        "wss://generativelanguage.googleapis.com/ws/"
        f"google.ai.generativelanguage.v1beta.GenerativeService.BidiGenerateContent?key={keys[0]}"
    )
    _write_voice_state(active=True, pid=os.getpid(), state="connecting", model=chosen_voice, reasoningModel=reasoning_model, error="")
    try:
        ws = _SimpleWS(ws_url)
        ws.sock.settimeout(None)
    except Exception as exc:
        _write_voice_state(active=False, state="error", error=str(exc))
        return 1

    saved_handle = _load_resumption_handle()
    setup_msg = {
        "setup": {
            "model": f"models/{chosen_voice}",
            "generationConfig": {
                "responseModalities": ["AUDIO"],
                "speechConfig": {"voiceConfig": {"prebuiltVoiceConfig": {"voiceName": "Aoede"}}},
            },
            "sessionResumption": {"handle": saved_handle} if saved_handle else {},
            "inputAudioTranscription": {},
            "outputAudioTranscription": {},
            "systemInstruction": {
                "parts": [{
                    "text": (
                        "You are Apsara, a concise, friendly voice gaming assistant inside Game Manager. "
                        "Use list_library, control_game, navigate_ui, search_or_install_game, and look_at_screen directly. "
                        "Use troubleshoot_and_fix_game ONLY when the user has a game crash, bug, log issue, missing DLL, display/fullscreen issue, or needs a fix. "
                        "Tools run asynchronously in the background—keep responses brief (1-2 sentences)."
                    )
                }]
            },
            "tools": [{
                "functionDeclarations": [
                    {
                        "name": "list_library",
                        "behavior": "NON_BLOCKING",
                        "description": "List installed games, running/installing status, display settings, and health.",
                        "parameters": {"type": "OBJECT", "properties": {}},
                    },
                    {
                        "name": "control_game",
                        "behavior": "NON_BLOCKING",
                        "description": "Play, pause, resume, stop, kill, restart, or check status of a game.",
                        "parameters": {
                            "type": "OBJECT",
                            "properties": {
                                "action": {"type": "STRING", "description": "play, pause, resume, stop, kill, restart, or status"},
                                "game_id": {"type": "STRING", "description": "Game ID"},
                            },
                            "required": ["action"],
                        },
                    },
                    {
                        "name": "navigate_ui",
                        "behavior": "NON_BLOCKING",
                        "description": "Navigate Game Manager UI to a view (home, library, store, downloads, settings), game, or page.",
                        "parameters": {
                            "type": "OBJECT",
                            "properties": {
                                "view": {"type": "STRING"},
                                "game_id": {"type": "STRING"},
                                "page": {"type": "STRING"},
                                "slug": {"type": "STRING"},
                            },
                        },
                    },
                    {
                        "name": "search_or_install_game",
                        "behavior": "NON_BLOCKING",
                        "description": "Search the Game Manager store or install a game by slug.",
                        "parameters": {
                            "type": "OBJECT",
                            "properties": {
                                "query": {"type": "STRING"},
                                "install_slug": {"type": "STRING"},
                            },
                        },
                    },
                    {
                        "name": "look_at_screen",
                        "behavior": "NON_BLOCKING",
                        "description": "Capture a screenshot of the user's focused monitor (game window or Game Manager UI) to visually inspect what is on screen.",
                        "parameters": {"type": "OBJECT", "properties": {}},
                    },
                    {
                        "name": "troubleshoot_and_fix_game",
                        "behavior": "NON_BLOCKING",
                        "description": "Delegate deep game troubleshooting, crash log analysis, DLL/registry fixes, or display/mouse repairs to Gemini 4 Hydrogen.",
                        "parameters": {
                            "type": "OBJECT",
                            "properties": {"request": {"type": "STRING", "description": "Problem description to diagnose and fix"}},
                            "required": ["request"],
                        },
                    },
                    {
                        "name": "bye",
                        "behavior": "NON_BLOCKING",
                        "description": "End the Apsara voice session politely with a short farewell message when the user says bye, goodbye, or asks to stop/exit.",
                        "parameters": {
                            "type": "OBJECT",
                            "properties": {"message": {"type": "STRING", "description": "Short farewell message to display and say"}},
                        },
                    },
                ]
            }],
        }
    }
    ws.send_text(json.dumps(setup_msg))

    aec_src, aec_snk = _ensure_echo_cancel()
    mute_flag = CONFIG_DIR / "apsara_voice.muted"
    mute_flag.unlink(missing_ok=True)
    stop_flag = threading.Event()
    speaking_until = 0.0

    rec_cmd = ["parecord", "--raw", "--rate=16000", "--channels=1", "--format=s16le"]
    if aec_src:
        rec_cmd += ["--device", aec_src]
    play_cmd = ["paplay", "--raw", "--rate=24000", "--channels=1", "--format=s16le"]
    if aec_snk:
        play_cmd += ["--device", aec_snk]

    rec = subprocess.Popen(rec_cmd, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
    play = subprocess.Popen(play_cmd, stdin=subprocess.PIPE, stderr=subprocess.DEVNULL)

    def mic_loop() -> None:
        assert rec.stdout is not None
        while not stop_flag.is_set():
            pcm = rec.stdout.read(3200)
            if not pcm:
                break
            # Hardware/WebRTC AEC + software speaker-gate so webcam mic never echoes Apsara
            if mute_flag.exists() or time.time() < speaking_until:
                continue
            try:
                ws.send_text(json.dumps({
                    "realtimeInput": {
                        "audio": {"mimeType": "audio/pcm;rate=16000", "data": base64.b64encode(pcm).decode()}
                    }
                }))
            except OSError:
                break

    def alert_loop() -> None:
        """Proactively push install/crash events from activity.log into the live session."""
        log_path = game_manager.ACTIVITY_PATH
        pos = log_path.stat().st_size if log_path.is_file() else 0
        while not stop_flag.is_set():
            time.sleep(2.0)
            if not log_path.is_file():
                continue
            try:
                size = log_path.stat().st_size
                if size <= pos:
                    continue
                with log_path.open("r", errors="replace") as fh:
                    fh.seek(pos)
                    new_lines = fh.read().splitlines()
                pos = size
                for line in new_lines:
                    try:
                        ev = json.loads(line)
                    except ValueError:
                        continue
                    if ev.get("kind") in ("install", "crash", "doctor") and ev.get("message"):
                        ws.send_text(json.dumps({
                            "clientContent": {
                                "turns": [{
                                    "role": "user",
                                    "parts": [{"text": f"[System Alert - {ev['kind'].upper()}]: {ev['message']}. Briefly inform the user."}]
                                }],
                                "turnComplete": True,
                            }
                        }))
            except OSError:
                pass

    mic_thread = threading.Thread(target=mic_loop, daemon=True)
    alert_thread = threading.Thread(target=alert_loop, daemon=True)
    _write_voice_state(active=True, muted=False, pid=os.getpid(), state="listening", model=chosen_voice, reasoningModel=reasoning_model, transcript="", activity="")
    mic_thread.start()
    alert_thread.start()

    bye_requested = False

    def run_tool_async(fc: dict) -> None:
        nonlocal bye_requested
        name = fc.get("name", "")
        args = fc.get("args") or {}
        if name == "bye":
            farewell = str(args.get("message") or "Goodbye! Have fun gaming!")
            bye_requested = True
            _write_voice_state(state="goodbye", activity=farewell)
            res = {"ok": True, "farewell": farewell}
        elif name == "look_at_screen":
            _write_voice_state(state="thinking", activity="Looking at screen…")
            b64 = _capture_screen_b64()
            if b64:
                try:
                    ws.send_text(json.dumps({"realtimeInput": {"video": {"mimeType": "image/png", "data": b64}}}))
                    res = {"ok": True, "captured": True}
                except OSError as exc:
                    res = {"ok": False, "error": str(exc)}
            else:
                res = {"ok": False, "error": "Could not capture screen"}
        elif name == "troubleshoot_and_fix_game":
            _write_voice_state(state="thinking", activity="Fixing with 4 Hydrogen…")
            res = ask(str(args.get("request") or ""), model=reasoning_model)
        elif name in TOOL_DISPATCH:
            _write_voice_state(state="thinking", activity=name.replace("_", " "))
            res = TOOL_DISPATCH[name](args)
        else:
            res = {"ok": False, "error": f"Unknown tool: {name}"}
        try:
            ws.send_text(json.dumps({
                "toolResponse": {
                    "functionResponses": [{
                        "id": fc.get("id"),
                        "name": name,
                        "response": {"result": res, "scheduling": "INTERRUPT" if name == "bye" else "WHEN_IDLE"},
                    }]
                }
            }))
        except OSError:
            pass
        if not bye_requested:
            _write_voice_state(activity="")

    try:
        greeted = bool(saved_handle)
        cur_transcript = ""
        turn_done = False
        while not stop_flag.is_set():
            raw = ws.recv_message()
            if raw is None:
                break
            msg = json.loads(raw)
            if "sessionResumptionUpdate" in msg:
                handle = (msg["sessionResumptionUpdate"] or {}).get("newHandle")
                if handle:
                    _save_resumption_handle(str(handle))
            if "setupComplete" in msg and not greeted:
                greeted = True
                ws.send_text(json.dumps({
                    "clientContent": {
                        "turns": [{
                            "role": "user",
                            "parts": [{"text": "Say hi briefly in 1 short sentence as Apsara, ready to help with their games."}]
                        }],
                        "turnComplete": True
                    }
                }))
            if "toolCall" in msg:
                for fc in msg["toolCall"].get("functionCalls") or []:
                    threading.Thread(target=run_tool_async, args=(fc,), daemon=True).start()
            sc = msg.get("serverContent") or {}
            in_tr = (sc.get("inputTranscription") or {}).get("text")
            if in_tr:
                if turn_done:
                    cur_transcript = ""
                    turn_done = False
                cur_transcript += in_tr
                _write_voice_state(transcript=cur_transcript.strip())
            if sc.get("turnComplete"):
                turn_done = True
                if bye_requested:
                    time.sleep(1.5)
                    stop_flag.set()
                    break
                _write_voice_state(state="muted" if mute_flag.exists() else "listening", activity="")
            mt = sc.get("modelTurn") or {}
            for part in mt.get("parts") or []:
                inline = part.get("inlineData") or {}
                if inline.get("data") and play.stdin:
                    audio_bytes = base64.b64decode(inline["data"])
                    speaking_until = max(speaking_until, time.time()) + (len(audio_bytes) / 48000.0) + 0.35
                    _write_voice_state(state="goodbye" if bye_requested else "speaking")
                    play.stdin.write(audio_bytes)
                    play.stdin.flush()
    except (OSError, EOFError, ValueError):
        pass
    finally:
        stop_flag.set()
        mute_flag.unlink(missing_ok=True)
        ws.close()
        rec.terminate()
        play.terminate()
        _write_voice_state(active=False, muted=False, state="idle", pid=0, transcript="", activity="")
    return 0


def main(argv: list[str]) -> int:
    if len(argv) >= 1 and argv[0] == "ask":
        body = json.loads(argv[1]) if len(argv) > 1 else {}
        res = ask(
            str(body.get("prompt") or ""),
            model=str(body.get("model") or DEFAULT_MODEL),
            history=body.get("history") or [],
        )
        print(json.dumps(res))
        return 0 if res.get("ok") else 1
    if len(argv) >= 1 and argv[0] == "models":
        print(json.dumps({"ok": True, "models": AVAILABLE_MODELS, "voiceModels": VOICE_MODELS, "voiceModel": LIVE_VOICE_MODEL, "default": DEFAULT_MODEL}))
        return 0
    if len(argv) >= 1 and argv[0] == "voice-start":
        model = str(argv[1]) if len(argv) > 1 else DEFAULT_MODEL
        vmodel = str(argv[2]) if len(argv) > 2 else LIVE_VOICE_MODEL
        return run_voice_session(model, vmodel)
    if len(argv) >= 1 and argv[0] == "voice-stop":
        st = store.read_json(APSARA_STATE_PATH, {})
        pid = st.get("pid")
        if pid and store.alive(pid):
            try:
                os.kill(int(pid), 15)
            except OSError:
                pass
        _write_voice_state(active=False, state="idle", pid=0)
        print(json.dumps({"ok": True, "active": False}))
        return 0
    if len(argv) >= 1 and argv[0] == "voice-toggle-mute":
        mute_flag = CONFIG_DIR / "apsara_voice.muted"
        if mute_flag.exists():
            mute_flag.unlink(missing_ok=True)
            _write_voice_state(muted=False, state="listening")
            print(json.dumps({"ok": True, "muted": False}))
        else:
            mute_flag.write_text("1")
            _write_voice_state(muted=True, state="muted")
            print(json.dumps({"ok": True, "muted": True}))
        return 0
    if len(argv) >= 1 and argv[0] == "voice-status":
        st = store.read_json(APSARA_STATE_PATH, {"active": False, "state": "idle"})
        if st.get("active") and not store.alive(st.get("pid")):
            st["active"] = False
            st["state"] = "idle"
        print(json.dumps({"ok": True, **st}))
        return 0
    print(json.dumps({"ok": False, "error": "Usage: apsara.py [ask|models|voice-start|voice-stop|voice-status]"}))
    return 1


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
