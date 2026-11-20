#!/usr/bin/env python3
"""Datapack v1.5.0 (2026-11-20, Quan's 'everything via our server'):

1. calls mirror flags recomputed from the ACTUAL server listings
   (data/pack-v15-listings/{xc,sono}.txt): every pre-mirrored pick
   from the 2026-11-20 top-up (15,450 files) is now flagged, so the
   apps play picks from tangoai.club instead of xeno-canto direct.
2. iNaturalist top-up for the 162 species whose xeno-canto
   recordings are all download-disabled: rows from
   ~/workspace/birds-inat/inat_calls.json (source=inaturalist,
   mirrored on tangoai.club/birds/inat/).
3. New photos table (10,735 species, 52,058 photos) from
   ~/workspace/birds-photos/photos_index.json; photo files live in
   the Tencent COS bucket and are reached through
   tangoai.club/birds/photos/<species>/<file> (nginx 302).

Outputs in data/pack/: birds.sqlite, birds.sqlite.gz (deterministic
gzip, mtime=0), manifest.json, manifest.server.json.
"""
import gzip
import hashlib
import json
import shutil
import sqlite3
from pathlib import Path

HERE = Path(__file__).parent
PACK = HERE / "pack"
LISTINGS = HERE / "pack-v15-listings"
INAT_JSON = Path.home() / "workspace/birds-inat/inat_calls.json"
PHOTOS_JSON = Path.home() / "workspace/birds-photos/photos_index.json"
VERSION = "1.5.0"
BUILT = "2026-11-20"
BASE = "https://tangoai.club/birds/pack"
XC_BASE = "https://tangoai.club/birds/xc"
SONO_BASE = "https://tangoai.club/birds/sono"


def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def main() -> None:
    xc_ids = {ln.strip()[:-4] for ln in
              (LISTINGS / "xc.txt").read_text().splitlines()
              if ln.strip().endswith(".mp3")}
    sono_ids = {ln.strip()[:-4] for ln in
                (LISTINGS / "sono.txt").read_text().splitlines()
                if ln.strip().endswith(".png")}
    print(f"listings: xc={len(xc_ids)} sono={len(sono_ids)}")

    sqlite_path = PACK / "birds.sqlite"
    con = sqlite3.connect(sqlite_path)
    con.execute("BEGIN")

    # 1) Mirror flags from server truth (xeno-canto rows only).
    rows = con.execute(
        "SELECT id, source_recording_id FROM calls WHERE source='xeno-canto'"
    ).fetchall()
    mirrored = 0
    for row_id, xc_id in rows:
        if xc_id in xc_ids:
            con.execute(
                "UPDATE calls SET is_mirror=1, mirror_url=? WHERE id=?",
                (f"{XC_BASE}/{xc_id}.mp3", row_id))
            mirrored += 1
        else:
            con.execute(
                "UPDATE calls SET is_mirror=0, mirror_url=NULL WHERE id=?",
                (row_id,))
        if xc_id in sono_ids:
            con.execute(
                "UPDATE calls SET sono_url=? WHERE id=?",
                (f"{SONO_BASE}/{xc_id}.png", row_id))
    print(f"calls: {len(rows)} XC rows, {mirrored} mirrored")

    # 2) iNaturalist top-up rows.
    inat = json.loads(INAT_JSON.read_text(encoding="utf-8"))
    inserted = 0
    for r in inat:
        cur = con.execute(
            """INSERT OR IGNORE INTO calls
               (species_id, source, source_recording_id, recordist,
                license, license_url, quality, call_type, length_sec,
                country, file_url, page_url, is_featured, commercial_ok,
                recorded_date, sono_url, mirror_url, is_mirror)
               VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)""",
            (r["species_id"], "inaturalist", r["source_recording_id"],
             r["recordist"], r["license"], r["license_url"], None, None,
             None, r["country"], r["file_url"], r["page_url"], 0,
             r["commercial_ok"], r["recorded_date"], None,
             r["mirror_url"], 1))
        inserted += cur.rowcount
    print(f"inat rows inserted: {inserted} (of {len(inat)})")

    # 3) Photos table.
    con.execute("DROP TABLE IF EXISTS photos")
    con.execute(
        """CREATE TABLE photos (
             species_id TEXT NOT NULL, idx INTEGER NOT NULL,
             file TEXT NOT NULL, source TEXT, author TEXT,
             license TEXT, license_url TEXT, page_url TEXT,
             width INTEGER, height INTEGER)""")
    photos = json.loads(PHOTOS_JSON.read_text(encoding="utf-8"))
    n_photos = 0
    for species_id, entries in photos.items():
        for i, e in enumerate(entries):
            con.execute(
                "INSERT INTO photos VALUES (?,?,?,?,?,?,?,?,?,?)",
                (species_id, i, Path(e["file"]).name, e.get("source"),
                 e.get("author"), e.get("license"), e.get("license_url"),
                 e.get("page_url"),
                 int(e["width"]) if str(e.get("width", "")).isdigit() else None,
                 int(e["height"]) if str(e.get("height", "")).isdigit() else None))
            n_photos += 1
    con.execute("CREATE INDEX idx_photos_species ON photos(species_id)")
    print(f"photos: {n_photos} rows / {len(photos)} species")

    con.commit()
    assert con.execute("PRAGMA integrity_check").fetchone()[0] == "ok"

    zero_playable = con.execute(
        """SELECT COUNT(*) FROM (SELECT species_id FROM calls
           GROUP BY species_id
           HAVING SUM(CASE WHEN file_url IS NOT NULL AND file_url != ''
                           THEN 1 ELSE 0 END) = 0)""").fetchone()[0]
    counts = {
        table: con.execute(f"SELECT COUNT(*) FROM {table}").fetchone()[0]
        for table in ("species", "names", "traits", "conservation",
                      "stickers", "subspecies", "notes_zh", "calls",
                      "sources", "photos")
    }
    mirror_calls = con.execute(
        "SELECT COUNT(*) FROM calls WHERE is_mirror=1").fetchone()[0]
    by_source = dict(con.execute(
        "SELECT source, COUNT(*) FROM calls GROUP BY source").fetchall())
    species_with_calls = con.execute(
        "SELECT COUNT(DISTINCT species_id) FROM calls").fetchone()[0]
    con.close()
    print("counts:", counts)
    print(f"mirror_calls={mirror_calls} by_source={by_source} "
          f"species_with_calls={species_with_calls} "
          f"zero_playable_species={zero_playable}")

    gz_path = PACK / "birds.sqlite.gz"
    with open(sqlite_path, "rb") as src, open(gz_path, "wb") as raw:
        with gzip.GzipFile(filename="", mode="wb", compresslevel=9,
                           fileobj=raw, mtime=0) as gz:
            shutil.copyfileobj(src, gz, 1 << 20)
    sqlite_sha, gz_sha = sha256(sqlite_path), sha256(gz_path)
    print("sqlite:", sqlite_path.stat().st_size, sqlite_sha)
    print("gz:", gz_path.stat().st_size, gz_sha)

    server_manifest = {
        "pack": "birds-datapack",
        "version": VERSION,
        "built": BUILT,
        "taxonomy": "AviList v2026",
        "sqlite": {"file": "birds.sqlite",
                   "size_bytes": sqlite_path.stat().st_size,
                   "sha256": sqlite_sha},
        "sqlite_gz": {"file": "birds.sqlite.gz",
                      "size_bytes": gz_path.stat().st_size,
                      "sha256": gz_sha},
        "counts": counts,
        "downloads": {"sqlite_gz": f"{BASE}/birds.sqlite.gz",
                      "manifest": f"{BASE}/manifest.json"},
    }
    (PACK / "manifest.server.json").write_text(
        json.dumps(server_manifest, indent=2, ensure_ascii=False) + "\n")

    release = json.loads((PACK / "manifest.json").read_text(encoding="utf-8"))
    release.update({
        "version": VERSION, "built": BUILT, "counts": counts,
        "calls_by_source": by_source,
        "species_with_calls": species_with_calls,
        "mirror_calls": mirror_calls,
        "sqlite": server_manifest["sqlite"],
        "sqlite_gz": server_manifest["sqlite_gz"],
    })
    (PACK / "manifest.json").write_text(
        json.dumps(release, indent=2, ensure_ascii=False) + "\n")
    print("manifests written")


if __name__ == "__main__":
    main()
