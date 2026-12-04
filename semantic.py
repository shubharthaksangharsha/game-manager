"""Semantic search for Game Manager using Gemini embeddings.

Mirrors the asymmetric retrieval pattern from apsara-dark:
- Model: gemini-embedding-2-preview (768-dim L2-normalized vectors)
- Document format: ``title: <title> | text: <metadata>``
- Query format: ``task: search result | query: <query>``
"""

from __future__ import annotations

import json
import os
import time
import urllib.error
import urllib.request
from pathlib import Path

import numpy as np

import store

MODEL = "gemini-embedding-2-preview"
DIM = 768
INDEX_PATH = store.CONFIG_DIR / "semantic_index.npz"
SYNC_PATH = store.CONFIG_DIR / "semantic_sync.json"
QUERY_CACHE_PATH = store.CONFIG_DIR / "semantic_queries.json"
BATCH_SIZE = 100
SIMILARITY_THRESHOLD = 0.48


def _post_json(url: str, body: dict, timeout: int = 30) -> dict:
    req = urllib.request.Request(
        url,
        data=json.dumps(body).encode("utf-8"),
        headers={"Content-Type": "application/json"},
    )
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        return json.load(resp)


def _normalize(vecs: np.ndarray) -> np.ndarray:
    norms = np.linalg.norm(vecs, axis=-1, keepdims=True)
    norms = np.where(norms == 0, 1.0, norms)
    return (vecs / norms).astype(np.float32)


def _document_text(entry: dict) -> str:
    parts: list[str] = []
    genres = ", ".join(entry.get("genres") or [])
    if genres:
        parts.append(f"genres: {genres}")
    if entry.get("year"):
        parts.append(f"year: {entry['year']}")
    if entry.get("developer"):
        parts.append(f"developer: {entry['developer']}")
    if entry.get("publisher"):
        parts.append(f"publisher: {entry['publisher']}")
    detail = store.cached_detail(entry["slug"])
    if detail and detail.get("about"):
        snippet = " ".join(detail["about"][:2])[:320].strip()
        if snippet:
            parts.append(snippet)
    meta = " | ".join(parts) or "classic Windows PC game"
    return f"title: {entry['title']} | text: {meta}"


def _batch_embed(texts: list[str], keys: list[str], start_key: int = 0) -> tuple[np.ndarray, int]:
    requests = [
        {
            "model": f"models/{MODEL}",
            "content": {"parts": [{"text": text}]},
            "outputDimensionality": DIM,
        }
        for text in texts
    ]
    last_err: Exception | None = None
    max_attempts = max(len(keys) * 5, 15)
    for attempt in range(max_attempts):
        key_idx = (start_key + attempt) % len(keys)
        url = (
            f"https://generativelanguage.googleapis.com/v1beta/models/"
            f"{MODEL}:batchEmbedContents?key={keys[key_idx]}"
        )
        try:
            payload = _post_json(url, {"requests": requests}, timeout=45)
            rows = [item["values"] for item in payload["embeddings"]]
            return _normalize(np.asarray(rows, dtype=np.float32)), (key_idx + 1) % len(keys)
        except urllib.error.HTTPError as exc:
            last_err = exc
            if exc.code == 429:
                # Rotate keys quickly first; once a full pass across keys hits 429, wait for quota window.
                if (attempt + 1) % len(keys) == 0:
                    time.sleep(min(25.0, 5.0 * ((attempt + 1) // len(keys))))
                else:
                    time.sleep(0.3)
            else:
                time.sleep(1.0)
        except (OSError, urllib.error.URLError, json.JSONDecodeError, KeyError, ValueError, TimeoutError) as exc:
            last_err = exc
            time.sleep(1.0)
    raise RuntimeError(f"Gemini embedding batch failed: {last_err}")


def embed_query(query: str, keys: list[str]) -> np.ndarray | None:
    clean = " ".join(query.strip().lower().split())
    if not clean or not keys:
        return None
    cache = store.read_json(QUERY_CACHE_PATH, {})
    if isinstance(cache, dict) and clean in cache:
        vec = np.asarray(cache[clean], dtype=np.float32)
        if vec.shape == (DIM,):
            return vec

    body = {
        "model": f"models/{MODEL}",
        "content": {"parts": [{"text": f"task: search result | query: {query.strip()}"}]},
        "outputDimensionality": DIM,
    }
    for key in keys:
        url = f"https://generativelanguage.googleapis.com/v1beta/models/{MODEL}:embedContent?key={key}"
        try:
            payload = _post_json(url, body, timeout=12)
            raw = np.asarray(payload["embedding"]["values"], dtype=np.float32)
            vec = _normalize(raw.reshape(1, -1))[0]
            if not isinstance(cache, dict):
                cache = {}
            cache[clean] = [round(float(x), 6) for x in vec]
            if len(cache) > 64:
                for old in list(cache.keys())[:-64]:
                    del cache[old]
            store.write_json(QUERY_CACHE_PATH, cache)
            return vec
        except (OSError, urllib.error.URLError, json.JSONDecodeError, KeyError, ValueError, TimeoutError):
            continue
    return None


def load_index() -> tuple[list[str], np.ndarray] | tuple[list[str], None]:
    if not INDEX_PATH.is_file():
        return [], None
    try:
        with np.load(INDEX_PATH, allow_pickle=False) as data:
            slugs = [str(s) for s in data["slugs"].tolist()]
            vectors = np.asarray(data["vectors"], dtype=np.float32)
        if len(slugs) != len(vectors):
            return [], None
        return slugs, vectors
    except (OSError, ValueError, KeyError):
        return [], None


def save_index(slugs: list[str], vectors: np.ndarray) -> None:
    INDEX_PATH.parent.mkdir(parents=True, exist_ok=True)
    tmp = INDEX_PATH.with_name(f".{INDEX_PATH.name}.{os.getpid()}.tmp.npz")
    np.savez(tmp, slugs=np.asarray(slugs), vectors=vectors.astype(np.float32))
    tmp.replace(INDEX_PATH)


def sync_state() -> dict:
    state = store.read_json(SYNC_PATH, {})
    if not isinstance(state, dict):
        state = {}
    if state.get("phase") == "indexing" and not store.alive(state.get("pid")):
        state["phase"] = "stopped"
    return state


def index_running() -> bool:
    return sync_state().get("phase") == "indexing"


def build_index(keys: list[str]) -> dict:
    catalog = store.load_catalog()
    if not catalog or not keys:
        return {"phase": "error", "error": "Catalog or Gemini API key missing"}

    existing_slugs, existing_vecs = load_index()
    existing_map: dict[str, np.ndarray] = {}
    if existing_vecs is not None:
        for idx, slug in enumerate(existing_slugs):
            existing_map[slug] = existing_vecs[idx]

    todo = [entry for entry in catalog if entry["slug"] not in existing_map]
    total = len(catalog)
    done = total - len(todo)
    state = {"phase": "indexing", "done": done, "total": total, "pid": os.getpid(), "started": time.time()}
    store.write_json(SYNC_PATH, state)

    key_idx = 0
    for start in range(0, len(todo), BATCH_SIZE):
        chunk = todo[start : start + BATCH_SIZE]
        texts = [_document_text(entry) for entry in chunk]
        vecs, key_idx = _batch_embed(texts, keys, start_key=key_idx)
        for idx, entry in enumerate(chunk):
            existing_map[entry["slug"]] = vecs[idx]
        done += len(chunk)
        state.update(done=done)
        store.write_json(SYNC_PATH, state)
        if (start // BATCH_SIZE + 1) % 2 == 0 or done >= total:
            ordered_slugs = [entry["slug"] for entry in catalog if entry["slug"] in existing_map]
            ordered_vecs = np.vstack([existing_map[slug] for slug in ordered_slugs])
            save_index(ordered_slugs, ordered_vecs)
        time.sleep(0.35)

    if not todo and existing_map:
        ordered_slugs = [entry["slug"] for entry in catalog if entry["slug"] in existing_map]
        ordered_vecs = np.vstack([existing_map[slug] for slug in ordered_slugs])
        save_index(ordered_slugs, ordered_vecs)

    final = {"phase": "done", "done": done, "total": total, "finished": time.time()}
    store.write_json(SYNC_PATH, final)
    return final


def search(query: str, keys: list[str], limit: int = 80, threshold: float = SIMILARITY_THRESHOLD) -> list[tuple[str, float]]:
    slugs, vectors = load_index()
    if vectors is None or len(slugs) == 0:
        return []
    qvec = embed_query(query, keys)
    if qvec is None:
        return []
    scores = vectors @ qvec
    order = np.argsort(scores)[::-1]
    results: list[tuple[str, float]] = []
    for idx in order[:limit]:
        score = float(scores[idx])
        if score < threshold:
            break
        results.append((slugs[int(idx)], score))
    return results
