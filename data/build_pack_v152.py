#!/usr/bin/env python3
"""Build datapack v1.5.2 from v1.5.0: add the Wikimedia Commons
top-up rows (~/workspace/birds-commons/gbif_calls.json — one
genuine recording, Lophura ignita; the three Macrocephalon maleo
hits were Lingua Libre word pronunciations and were excluded).
Everything else is inherited from the v1.5.0 pack unchanged.
"""
import csv
import gzip
import hashlib
import io
import json
import sqlite3
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).parent
PACK = ROOT / "pack"
GBIF_ROWS = Path("/home/hatch/workspace/birds-commons/gbif_calls.json")
VERSION = "1.5.2"
BUILD_TIME = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
BASE = "https://tangoai.club/birds/pack"


def sha256_file(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def main():
    rows = json.loads(GBIF_ROWS.read_text(encoding="utf-8"))
    con = sqlite3.connect(PACK / "birds.sqlite")
    cols = [r[1] for r in con.execute("PRAGMA table_info(calls)")]
    insert_cols = [c for c in cols if c != "id"]
    added = 0
    for r in rows:
        vals = []
        for c in insert_cols:
            if c == "is_featured":
                vals.append(1)
            elif c == "sono_url":
                vals.append(None)
            else:
                vals.append(r.get(c))
        cur = con.execute(
            f"INSERT OR IGNORE INTO calls ({', '.join(insert_cols)}) "
            f"VALUES ({', '.join('?' * len(insert_cols))})", vals)
        added += cur.rowcount
    con.commit()
    print(f"gbif rows added: {added}")

    assert con.execute("PRAGMA integrity_check").fetchone()[0] == "ok"
    counts = {t: con.execute(f"SELECT COUNT(*) FROM {t}").fetchone()[0]
              for t in ("species", "names", "calls", "traits", "conservation",
                        "stickers", "subspecies", "notes_zh", "sources", "photos")}
    mirrored = con.execute(
        "SELECT COUNT(*) FROM calls WHERE is_mirror = 1").fetchone()[0]
    zero_playable = con.execute(
        """SELECT COUNT(*) FROM (SELECT species_id FROM calls GROUP BY species_id
           HAVING SUM(CASE WHEN file_url IS NOT NULL AND file_url != ''
                           THEN 1 ELSE 0 END) = 0)""").fetchone()[0]
    print("counts:", counts, "| mirrored:", mirrored,
          "| zero-playable:", zero_playable)
    assert zero_playable == 74, zero_playable

    lic = con.execute(
        """SELECT source, source_recording_id, species_id, recordist, license,
                  license_url FROM calls ORDER BY source, source_recording_id"""
    ).fetchall()
    with open(PACK / "licenses.csv", "w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow(["source", "source_recording_id", "species_id",
                    "recordist", "license", "license_url"])
        w.writerows(lic)
    con.close()

    raw = (PACK / "birds.sqlite").read_bytes()
    buf = io.BytesIO()
    with gzip.GzipFile(filename="", mode="wb", compresslevel=9,
                       fileobj=buf, mtime=0) as g:
        g.write(raw)
    gz = buf.getvalue()
    (PACK / "birds.sqlite.gz").write_bytes(gz)

    stats = {
        "species": counts["species"],
        "names": counts["names"],
        "calls": counts["calls"],
        "calls_mirrored": mirrored,
        "zero_playable_species": zero_playable,
        "photos": counts["photos"],
        "photos_species": 10735,
        "subspecies": counts["subspecies"],
        "notes_zh": counts["notes_zh"],
    }
    manifest = {
        "pack_version": VERSION,
        "schema_version": 1,
        "built_at": BUILD_TIME,
        "min_app_version": "0.1.0",
        "files": {
            "sqlite_gz": {
                "url": f"{BASE}/birds.sqlite.gz",
                "sha256": hashlib.sha256(gz).hexdigest(),
                "bytes": len(gz),
            },
            "sqlite": {"sha256": hashlib.sha256(raw).hexdigest(),
                       "bytes": len(raw)},
        },
        "stats": stats,
    }
    (PACK / "manifest.json").write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2), encoding="utf-8")
    server_manifest = {
        "pack": "birds-datapack",
        "version": VERSION,
        "built": "2026-11-20",
        "taxonomy": "AviList v2026",
        "sqlite": {"file": "birds.sqlite",
                   "size_bytes": len(raw),
                   "sha256": manifest["files"]["sqlite"]["sha256"]},
        "sqlite_gz": {"file": "birds.sqlite.gz",
                      "size_bytes": len(gz),
                      "sha256": manifest["files"]["sqlite_gz"]["sha256"]},
        "counts": counts,
        "downloads": {"sqlite_gz": f"{BASE}/birds.sqlite.gz",
                      "manifest": f"{BASE}/manifest.json"},
    }
    (PACK / "manifest.server.json").write_text(
        json.dumps(server_manifest, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"v{VERSION}: gz {len(gz)} B sha256 {manifest['files']['sqlite_gz']['sha256']}")
    print(f"sqlite sha256 {manifest['files']['sqlite']['sha256']}")


if __name__ == "__main__":
    main()
