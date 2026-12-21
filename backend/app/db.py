from __future__ import annotations

import json
import os
import sqlite3
import time
from pathlib import Path
from typing import Any, Dict, List, Optional

from .config import CACHE_TTL_SECONDS, DEFAULT_DB_PATH


def get_db_path() -> str:
    return os.getenv("KDP_DB_PATH", DEFAULT_DB_PATH)


def _connect() -> sqlite3.Connection:
    db_path = Path(get_db_path())
    db_path.parent.mkdir(parents=True, exist_ok=True)
    conn = sqlite3.connect(str(db_path), timeout=10)
    conn.row_factory = sqlite3.Row
    return conn


def init_db() -> None:
    with _connect() as conn:
        conn.executescript(
            """
            CREATE TABLE IF NOT EXISTS search_cache (
                cache_key TEXT PRIMARY KEY,
                payload_json TEXT NOT NULL,
                expires_at INTEGER NOT NULL
            );

            CREATE TABLE IF NOT EXISTS saved_niches (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                keyword TEXT NOT NULL,
                marketplace TEXT NOT NULL DEFAULT 'us',
                department TEXT NOT NULL DEFAULT 'digital-text',
                score REAL NOT NULL,
                grade TEXT NOT NULL,
                notes TEXT DEFAULT '',
                snapshot_json TEXT DEFAULT '{}',
                created_at INTEGER NOT NULL
            );

            CREATE TABLE IF NOT EXISTS search_history (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                keyword TEXT NOT NULL,
                marketplace TEXT NOT NULL DEFAULT 'us',
                score REAL NOT NULL,
                suggestions_count INTEGER NOT NULL DEFAULT 0,
                competitors_count INTEGER NOT NULL DEFAULT 0,
                searched_at INTEGER NOT NULL
            );
            """
        )


def cache_get(key: str) -> Optional[Any]:
    now = int(time.time())
    with _connect() as conn:
        row = conn.execute(
            "SELECT payload_json, expires_at FROM search_cache WHERE cache_key = ?",
            (key,),
        ).fetchone()
        if not row:
            return None
        if row["expires_at"] < now:
            conn.execute("DELETE FROM search_cache WHERE cache_key = ?", (key,))
            return None
        return json.loads(row["payload_json"])


def cache_set(key: str, payload: Any, ttl_seconds: int = CACHE_TTL_SECONDS) -> None:
    expires_at = int(time.time()) + ttl_seconds
    with _connect() as conn:
        conn.execute(
            """
            INSERT INTO search_cache (cache_key, payload_json, expires_at)
            VALUES (?, ?, ?)
            ON CONFLICT(cache_key) DO UPDATE SET
                payload_json = excluded.payload_json,
                expires_at = excluded.expires_at
            """,
            (key, json.dumps(payload, ensure_ascii=False), expires_at),
        )


def add_history(
    keyword: str,
    marketplace: str,
    score: float,
    suggestions_count: int,
    competitors_count: int,
) -> None:
    with _connect() as conn:
        conn.execute(
            """
            INSERT INTO search_history (keyword, marketplace, score, suggestions_count, competitors_count, searched_at)
            VALUES (?, ?, ?, ?, ?, ?)
            """,
            (keyword, marketplace, score, suggestions_count, competitors_count, int(time.time())),
        )


def list_history(limit: int = 25) -> List[Dict[str, Any]]:
    with _connect() as conn:
        rows = conn.execute(
            "SELECT * FROM search_history ORDER BY searched_at DESC LIMIT ?",
            (limit,),
        ).fetchall()
    return [dict(r) for r in rows]


def save_niche(
    keyword: str,
    marketplace: str,
    department: str,
    score: float,
    grade: str,
    notes: str = "",
    snapshot: Optional[Dict[str, Any]] = None,
) -> Dict[str, Any]:
    created_at = int(time.time())
    with _connect() as conn:
        cur = conn.execute(
            """
            INSERT INTO saved_niches (keyword, marketplace, department, score, grade, notes, snapshot_json, created_at)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?)
            """,
            (
                keyword.strip(),
                marketplace,
                department,
                score,
                grade,
                notes.strip(),
                json.dumps(snapshot or {}, ensure_ascii=False),
                created_at,
            ),
        )
        row = conn.execute("SELECT * FROM saved_niches WHERE id = ?", (cur.lastrowid,)).fetchone()
    item = dict(row)
    item["snapshot"] = json.loads(item.pop("snapshot_json") or "{}")
    return item


def list_saved_niches() -> List[Dict[str, Any]]:
    with _connect() as conn:
        rows = conn.execute("SELECT * FROM saved_niches ORDER BY created_at DESC").fetchall()
    items = []
    for row in rows:
        item = dict(row)
        item["snapshot"] = json.loads(item.pop("snapshot_json") or "{}")
        items.append(item)
    return items


def delete_saved_niche(niche_id: int) -> bool:
    with _connect() as conn:
        cur = conn.execute("DELETE FROM saved_niches WHERE id = ?", (niche_id,))
        return cur.rowcount > 0
