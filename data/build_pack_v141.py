#!/usr/bin/env python3
"""Datapack v1.4.1: sticker delivery moves from jsDelivr (花叔's repo
CDN) to our own server (tangoai.club/birds/stickers/...) — 泉
2026-11-19. Only stickers.cdn_url changes; all other data is v1.4.0.

Outputs in data/pack/: birds.sqlite, birds.sqlite.gz (deterministic
gzip, mtime=0), manifest.json (release manifest), and
manifest.server.json (the Worker-shaped manifest the App parses,
served from tangoai.club/birds/pack/manifest.json with downloads
pointing at tangoai.club).
"""
import gzip
import hashlib
import json
import shutil
import sqlite3
from pathlib import Path

PACK = Path(__file__).parent / "pack"
OLD_PREFIX = "https://cdn.jsdelivr.net/gh/alchaincyf/huashu-bird-sticker@main/"
NEW_PREFIX = "https://tangoai.club/birds/"
VERSION = "1.4.1"
BUILT = "2026-11-19"
BASE = "https://tangoai.club/birds/pack"


def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def main() -> None:
    sqlite_path = PACK / "birds.sqlite"
    con = sqlite3.connect(sqlite_path)
    total = con.execute("SELECT COUNT(*) FROM stickers").fetchone()[0]
    matched = con.execute(
        "SELECT COUNT(*) FROM stickers WHERE cdn_url LIKE ?", (OLD_PREFIX + "%",)
    ).fetchone()[0]
    assert matched == total, f"prefix mismatch: {matched}/{total}"
    con.execute(
        "UPDATE stickers SET cdn_url = ? || substr(cdn_url, ?)",
        (NEW_PREFIX, len(OLD_PREFIX) + 1),
    )
    con.commit()
    left = con.execute(
        "SELECT COUNT(*) FROM stickers WHERE cdn_url LIKE 'https://cdn.jsdelivr.net/%'"
    ).fetchone()[0]
    assert left == 0, f"{left} jsDelivr URLs remain"
    sample = con.execute(
        "SELECT cdn_url FROM stickers WHERE species_id='Alcedo_atthis'"
    ).fetchone()[0]
    print("sample:", sample)
    assert con.execute("PRAGMA integrity_check").fetchone()[0] == "ok"
    counts = {
        table: con.execute(f"SELECT COUNT(*) FROM {table}").fetchone()[0]
        for table in ("species", "names", "traits", "conservation",
                      "stickers", "subspecies", "notes_zh", "calls", "sources")
    }
    con.close()
    print("counts:", counts)

    gz_path = PACK / "birds.sqlite.gz"
    with open(sqlite_path, "rb") as src, open(gz_path, "wb") as raw:
        with gzip.GzipFile(filename="", mode="wb", compresslevel=9,
                           fileobj=raw, mtime=0) as gz:
            shutil.copyfileobj(src, gz, 1 << 20)
    sqlite_sha, gz_sha = sha256(sqlite_path), sha256(gz_path)
    print("sqlite:", sqlite_path.stat().st_size, sqlite_sha)
    print("gz:", gz_path.stat().st_size, gz_sha)

    # Server manifest: same shape the Worker /v1/manifest returns and
    # BirdsAPI.Manifest decodes (version, built, sqlite_gz, downloads).
    server_manifest = {
        "pack": "birds-datapack",
        "version": VERSION,
        "built": BUILT,
        "taxonomy": "AviList v2026",
        "sqlite": {
            "file": "birds.sqlite",
            "size_bytes": sqlite_path.stat().st_size,
            "sha256": sqlite_sha,
        },
        "sqlite_gz": {
            "file": "birds.sqlite.gz",
            "size_bytes": gz_path.stat().st_size,
            "sha256": gz_sha,
        },
        "counts": counts,
        "downloads": {
            "sqlite_gz": f"{BASE}/birds.sqlite.gz",
            "manifest": f"{BASE}/manifest.json",
        },
    }
    (PACK / "manifest.server.json").write_text(
        json.dumps(server_manifest, indent=2, ensure_ascii=False) + "\n")
    print("manifest.server.json written")


if __name__ == "__main__":
    main()
