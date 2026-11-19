#!/usr/bin/env python3
"""Birds API — self-hosted on the tangoai.club server.

Migrated from the Cloudflare Worker on 2026-11-19 (Quan's directive:
the App talks to our own backend directly). Python 3 stdlib only
(http.server + sqlite3), supervised by systemd (birds-api.service),
listening on 127.0.0.1:8737; nginx proxies /v1/ and /health to it.

Endpoint shapes are byte-compatible with the Worker version:
  GET  /health           {ok, service, version}
  GET  /v1/daily-bird    daily_bird table first, else a deterministic
                         Asia/Shanghai rotation over the quiz seed
  GET  /v1/quiz?count=5  shuffled questions built from the seed set;
                         the answer ships with the question and the
                         App checks locally (accepted tradeoff)
  POST /v1/feedback      validated insert into the feedback table

The datapack (manifest + birds.sqlite.gz) and all media are static
files under tangoai.club/birds/ — not served from here.
"""
import json
import random
import sqlite3
from datetime import date, datetime
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlparse, parse_qs
from zoneinfo import ZoneInfo

BASE = Path(__file__).parent
DB_PATH = BASE / "birds-api.sqlite"
SEED_PATH = BASE / "quiz_seed.json"
API_VERSION = "0.3.0"
EPOCH = date(1970, 1, 1)
FEEDBACK_TYPES = {"correction", "suggestion", "bug", "other"}

SEED = json.loads(SEED_PATH.read_text(encoding="utf-8"))


def db() -> sqlite3.Connection:
    con = sqlite3.connect(DB_PATH)
    con.execute(
        """CREATE TABLE IF NOT EXISTS daily_bird (
             date TEXT PRIMARY KEY, species_id TEXT NOT NULL, note TEXT)"""
    )
    con.execute(
        """CREATE TABLE IF NOT EXISTS feedback (
             id INTEGER PRIMARY KEY AUTOINCREMENT,
             created_at TEXT NOT NULL DEFAULT (datetime('now')),
             type TEXT NOT NULL, species_id TEXT, message TEXT NOT NULL,
             contact TEXT, app_version TEXT, platform TEXT)"""
    )
    return con


def today_shanghai() -> date:
    return datetime.now(ZoneInfo("Asia/Shanghai")).date()


def daily_bird() -> tuple[dict, int]:
    today = today_shanghai()
    date_str = today.isoformat()
    try:
        con = db()
        row = con.execute(
            "SELECT species_id, note FROM daily_bird WHERE date = ?",
            (date_str,),
        ).fetchone()
        con.close()
        if row:
            return {"date": date_str, "species_id": row[0],
                    "note": row[1], "source": "schedule"}, 300
    except sqlite3.Error:
        pass  # fall through to rotation, like the Worker
    day_index = (today - EPOCH).days
    pick = SEED[day_index % len(SEED)]
    return {"date": date_str, "species_id": pick["species_id"],
            "note": None, "source": "rotation"}, 300


def quiz(params: dict) -> tuple[dict, int]:
    raw = params.get("count", ["5"])[0]
    try:
        count = int(raw)
    except (TypeError, ValueError):
        count = 5
    if count == 0:
        count = 5
    count = min(max(count, 1), len(SEED))
    items = random.sample(SEED, count)
    questions = []
    for item in items:
        others = [s for s in SEED if s["species_id"] != item["species_id"]]
        distractors = random.sample(others, 3)
        options = [{"species_id": s["species_id"], "name_zh": s["name_zh"],
                    "name_en": s["name_en"]}
                   for s in random.sample([item, *distractors], 4)]
        questions.append({
            "audio_url": item["audio_url"],
            "call_type": item["call_type"],
            "license": item["license"],
            "recordist": item["recordist"],
            "source_page": item["page_url"],
            "options": options,
            "answer_species_id": item["species_id"],
        })
    return {"count": len(questions), "questions": questions}, 60


def feedback(body: bytes) -> tuple[dict, int]:
    try:
        data = json.loads(body.decode("utf-8"))
        if not isinstance(data, dict):
            raise ValueError("not an object")
    except (ValueError, UnicodeDecodeError):
        return {"ok": False, "error": "invalid_json"}, 400
    message = data.get("message")
    message = message.strip() if isinstance(message, str) else ""
    if not message or len(message) > 2000:
        return {"ok": False, "error": "message_required_max_2000_chars"}, 400
    ftype = data.get("type")
    ftype = ftype if ftype in FEEDBACK_TYPES else "other"

    def sliced(key: str, limit: int):
        v = data.get(key)
        return v[:limit] if isinstance(v, str) else None

    try:
        con = db()
        cur = con.execute(
            "INSERT INTO feedback (type, species_id, message, contact,"
            " app_version, platform) VALUES (?, ?, ?, ?, ?, ?)",
            (ftype, sliced("species_id", 80), message,
             sliced("contact", 120), sliced("app_version", 40),
             sliced("platform", 40)),
        )
        con.commit()
        row_id = cur.lastrowid
        con.close()
        return {"ok": True, "stored": True, "id": row_id}, 201
    except sqlite3.Error:
        return {"ok": True, "stored": False}, 202


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, fmt, *args):  # keep journald quiet
        pass

    def _json(self, data: dict, status: int = 200, cache: int = 0) -> None:
        body = json.dumps(data, ensure_ascii=False).encode("utf-8")
        self.send_response(status)
        self.send_header("content-type", "application/json; charset=utf-8")
        self.send_header("access-control-allow-origin", "*")
        if cache > 0:
            self.send_header("cache-control", f"public, max-age={cache}")
        self.send_header("content-length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_OPTIONS(self) -> None:
        self.send_response(204)
        self.send_header("access-control-allow-origin", "*")
        self.send_header("access-control-allow-methods", "GET, POST, OPTIONS")
        self.send_header("access-control-allow-headers", "content-type")
        self.send_header("content-length", "0")
        self.end_headers()

    def do_GET(self) -> None:
        parsed = urlparse(self.path)
        path = parsed.path.rstrip("/") or "/"
        if path == "/health":
            self._json({"ok": True, "service": "birds-api",
                        "version": API_VERSION})
        elif path == "/v1/daily-bird":
            data, cache = daily_bird()
            self._json(data, 200, cache)
        elif path == "/v1/quiz":
            data, cache = quiz(parse_qs(parsed.query))
            self._json(data, 200, cache)
        else:
            self._json({"ok": False, "error": "not_found", "path": path}, 404)

    def do_POST(self) -> None:
        parsed = urlparse(self.path)
        path = parsed.path.rstrip("/") or "/"
        if path == "/v1/feedback":
            length = int(self.headers.get("content-length") or 0)
            body = self.rfile.read(length) if length > 0 else b""
            data, status = feedback(body)
            self._json(data, status)
        else:
            self._json({"ok": False, "error": "not_found", "path": path}, 404)


if __name__ == "__main__":
    db().close()  # create tables up front
    server = ThreadingHTTPServer(("127.0.0.1", 8737), Handler)
    print("birds-api listening on 127.0.0.1:8737", flush=True)
    server.serve_forever()
