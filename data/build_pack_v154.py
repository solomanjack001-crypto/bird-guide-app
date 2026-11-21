#!/usr/bin/env python3
"""Build datapack v1.5.4 from v1.5.3: correct the mirror flags after
the xc -> COS migration (2026-11-21). The COS listing is the ground
truth: every calls row whose xc mirror_url has no object in COS gets
mirror_url=NULL and is_mirror=0, so the App falls back to the
/v1/xc/<id>.mp3 pull-through instead of a guaranteed COS 404.

Expected scope (verified by dry run before this builder was written):
exactly 2 rows — XC 121756 and XC 125315 (Pterodroma hypoleuca), the
two recordings whose source files are unrecoverable (the other 12 of
the 14 "unrecoverable" refetch ids were genuine mirrors all along and
are present on COS). Everything else is inherited from v1.5.3.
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
COS_LIST = Path("/home/hatch/workspace/xc-cos-transit/cos_xc_list.txt")
VERSION = "1.5.4"
BUILD_TIME = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
BASE = "https://tangoai.club/birds/pack"
EXPECTED_FIXED = {"121756", "125315"}


def sha256_file(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def main():
    cos_keys = set()
    for line in COS_LIST.read_text(encoding="utf-8").splitlines():
        parts = line.split("\t")
        if parts[0] != "TOTAL":
            cos_keys.add(parts[0])
    print(f"COS xc objects: {len(cos_keys)}")
    assert len(cos_keys) == 34340, len(cos_keys)

    con = sqlite3.connect(PACK / "birds.sqlite")
    rows = con.execute(
        "SELECT id, source_recording_id FROM calls "
        "WHERE mirror_url LIKE 'https://tangoai.club/birds/xc/%'").fetchall()
    to_fix = []
    for rid, rec in rows:
        if f"xc/{rec}.mp3" not in cos_keys:
            to_fix.append((rid, rec))
    fixed_ids = {rec for _, rec in to_fix}
    print(f"rows to fix: {len(to_fix)} {sorted(fixed_ids)}")
    assert fixed_ids == EXPECTED_FIXED, fixed_ids

    for rid, _ in to_fix:
        con.execute(
            "UPDATE calls SET mirror_url = NULL, is_mirror = 0 WHERE id = ?",
            (rid,))
    con.commit()
    changed = con.execute("SELECT changes()").fetchone()[0]
    print(f"rows updated: {len(to_fix)}")
    for rid, rec in to_fix:
        row = con.execute(
            "SELECT is_mirror, mirror_url FROM calls WHERE id = ?",
            (rid,)).fetchone()
        assert row == (0, None), (rid, row)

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
    assert counts["calls"] == 35039 and counts["species"] == 11011
    assert mirrored == 34552, mirrored
    assert zero_playable == 64, zero_playable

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
        "built": "2026-11-21",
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
