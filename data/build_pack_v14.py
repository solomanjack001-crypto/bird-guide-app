#!/usr/bin/env python3
"""Datapack v1.4: mirror expansion on top of v1.3.1 (same three
additions as v1.3, re-run idempotently; what changes is the mirror
set: the prototype team's gen_audio v2 picks, up to 5 per species).

1. species.xc_count — total xeno-canto recordings per species, from
   species_master.csv (Quan's WorkBuddy crawl bookkeeping). The guide
   grid and detail header show this as the species' total call count.
2. calls.sono_url — small sonogram thumbnail per XC recording, parsed
   from the crawl CSV's sono JSON. Mirror picks point at our own hosted
   thumbnails instead (see 3).
3. Mirror picks — the prototype team's per-species featured recording
   (prototype/records.json: quality A->B->C->D/E, song first,
   newest first, up to 5 per species, 18,889 recordings / 9,800 species) merged in as calls.is_mirror = 1 with
   calls.mirror_url = https://tangoai.club/birds/xc/<id>.mp3 (the files
   are uploaded to the TangoAI server separately). Picks not already in
   the calls table (different selection criteria than v1.2) are inserted
   with full metadata from the crawl CSV; recordist for mirror rows
   comes from records.json, which carries it. Non-mirror bulk rows keep
   recordist NULL until xc_rec.csv.gz (extract_xc_rec.py) is available.

License policy unchanged (2026-11-17): no commercial gate for the
personal app; license recorded per row with commercial_ok flag.
"""
import csv
import gzip
import json
import re
import sqlite3
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent
DB = ROOT / "pack" / "birds.sqlite"
CSV_GZ = ROOT / "incoming-2026-11-18" / "recordings.csv.gz"
MASTER_CSV = ROOT / "incoming-2026-11-18" / "species_master.csv"
RECORDS_JSON = ROOT / "incoming-2026-11-19" / "prototype" / "records.json"
MIRROR_BASE = "https://tangoai.club/birds"


def parse_length(text: str):
    if not text:
        return None
    parts = str(text).strip().split(":")
    try:
        nums = [float(p) for p in parts]
    except ValueError:
        return None
    total = 0.0
    for n in nums:
        total = total * 60 + n
    return total


def license_short(url: str):
    if not url:
        return "", 0
    m = re.search(r"/licenses/([a-z-]+)/([0-9.]+)/?", url)
    if not m:
        return url, 0
    slug, ver = m.group(1), m.group(2)
    commercial_ok = 0 if ("nc" in slug.split("-") or "nd" in slug.split("-")) else 1
    return f"CC {slug.upper()} {ver}", commercial_ok


def main():
    con = sqlite3.connect(DB)
    cur = con.cursor()

    # --- schema -------------------------------------------------------
    scols = [r[1] for r in cur.execute("PRAGMA table_info(species)")]
    if "xc_count" not in scols:
        cur.execute("ALTER TABLE species ADD COLUMN xc_count INTEGER")
        print("added species.xc_count")
    ccols = [r[1] for r in cur.execute("PRAGMA table_info(calls)")]
    for col, ddl in (("sono_url", "ALTER TABLE calls ADD COLUMN sono_url TEXT"),
                     ("mirror_url", "ALTER TABLE calls ADD COLUMN mirror_url TEXT"),
                     ("is_mirror", "ALTER TABLE calls ADD COLUMN is_mirror INTEGER DEFAULT 0")):
        if col not in ccols:
            cur.execute(ddl)
            print(f"added calls.{col}")

    # --- 1. species.xc_count ------------------------------------------
    updated = 0
    with open(MASTER_CSV, encoding="utf-8", newline="") as f:
        for row in csv.DictReader(f):
            try:
                n = int(row["xc_recordings"])
            except (TypeError, ValueError):
                continue
            cur.execute("UPDATE species SET xc_count = ? WHERE id = ?", (n, row["species_id"]))
            updated += cur.rowcount
    print(f"xc_count updated for {updated} species")

    # --- load mirror picks ---------------------------------------------
    records = json.loads(RECORDS_JSON.read_text(encoding="utf-8"))
    mirror = {}  # xc_id (str) -> (species_id, rec dict)
    for sid, lst in records.items():
        for rec in lst:
            mirror[str(rec["xc"])] = (sid, rec)
    print(f"mirror picks: {len(mirror)} recordings / {len(records)} species")

    existing = {r[0] for r in cur.execute(
        "SELECT source_recording_id FROM calls WHERE source='xeno-canto'")}
    missing = {xid for xid in mirror if xid not in existing}
    print(f"mirror picks already in calls: {len(mirror) - len(missing)}; to insert: {len(missing)}")

    # --- 2+3. one pass over the crawl CSV ------------------------------
    sono_by_id = {}
    meta_by_id = {}
    wanted = existing | missing
    with gzip.open(CSV_GZ, "rt", encoding="utf-8", newline="") as f:
        for row in csv.DictReader(f):
            xid = row["xc_id"]
            if xid not in wanted:
                continue
            sono_raw = row.get("sono") or ""
            if sono_raw:
                try:
                    sono_by_id[xid] = json.loads(sono_raw).get("small")
                except json.JSONDecodeError:
                    pass
            if xid in missing:
                meta_by_id[xid] = row
    print(f"sono urls found: {len(sono_by_id)}; metadata for inserts: {len(meta_by_id)}")

    # sono_url for all existing XC calls (mirror rows overridden below)
    cur.executemany(
        "UPDATE calls SET sono_url = ? WHERE source='xeno-canto' AND source_recording_id = ?",
        [(url, xid) for xid, url in sono_by_id.items() if url and xid in existing],
    )

    # insert missing mirror picks
    rows = []
    for xid in missing:
        sid, rec = mirror[xid]
        meta = meta_by_id.get(xid, {})
        lic_url = meta.get("license") or rec.get("lic") or ""
        lic_name, commercial_ok = license_short(lic_url)
        rows.append((
            sid,
            "xeno-canto",
            xid,
            rec.get("rec") or None,
            lic_name,
            lic_url or None,
            (meta.get("quality") or rec.get("q") or "").strip() or None,
            (meta.get("sound_type") or rec.get("type") or "").strip() or None,
            parse_length(meta.get("length") or rec.get("len") or ""),
            (meta.get("country") or rec.get("cnt") or "").strip() or None,
            (meta.get("file_url") or "").strip() or None,
            (meta.get("url") or rec.get("url") or "").strip() or None,
            0,  # is_featured: the EP01 set keeps that flag
            commercial_ok,
            (meta.get("date") or rec.get("date") or "").strip() or None,
            f"{MIRROR_BASE}/sono/{xid}.png" if rec.get("sono") else sono_by_id.get(xid),
            f"{MIRROR_BASE}/xc/{xid}.mp3",
            1,
        ))
    cur.executemany(
        """INSERT OR IGNORE INTO calls
           (species_id, source, source_recording_id, recordist, license,
            license_url, quality, call_type, length_sec, country, file_url,
            page_url, is_featured, commercial_ok, recorded_date,
            sono_url, mirror_url, is_mirror)
           VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)""",
        rows,
    )
    print(f"inserted mirror rows: {cur.rowcount}")

    # flag + enrich mirror picks that were already in calls
    upd = 0
    for xid, (sid, rec) in mirror.items():
        if xid in missing:
            continue
        cur.execute(
            """UPDATE calls SET is_mirror = 1, mirror_url = ?,
                 sono_url = COALESCE(?, sono_url),
                 recordist = COALESCE(recordist, ?)
               WHERE source='xeno-canto' AND source_recording_id = ?""",
            (f"{MIRROR_BASE}/xc/{xid}.mp3",
             f"{MIRROR_BASE}/sono/{xid}.png" if rec.get("sono") else None,
             rec.get("rec") or None,
             xid),
        )
        upd += cur.rowcount
    print(f"existing rows flagged as mirror: {upd}")
    con.commit()

    # --- report + manifest ----------------------------------------------
    n_calls = cur.execute("SELECT COUNT(*) FROM calls").fetchone()[0]
    n_species = cur.execute("SELECT COUNT(DISTINCT species_id) FROM calls").fetchone()[0]
    n_mirror = cur.execute("SELECT COUNT(*) FROM calls WHERE is_mirror = 1").fetchone()[0]
    n_sono = cur.execute("SELECT COUNT(*) FROM calls WHERE sono_url IS NOT NULL").fetchone()[0]
    n_xc_count = cur.execute("SELECT COUNT(*) FROM species WHERE xc_count IS NOT NULL").fetchone()[0]
    by_source = dict(cur.execute("SELECT source, COUNT(*) FROM calls GROUP BY source"))
    print(f"total_calls={n_calls} species_with_calls={n_species} mirror={n_mirror} sono={n_sono} xc_count_species={n_xc_count}")
    con.close()

    mpath = ROOT / "pack" / "manifest.json"
    m = json.loads(mpath.read_text(encoding="utf-8"))
    m["version"] = "1.4.0"
    m["built"] = "2026-11-19"
    m["counts"]["calls"] = n_calls
    m["calls_by_source"] = by_source
    m["species_with_calls"] = n_species
    m["mirror_calls"] = n_mirror
    m["mirror_base"] = MIRROR_BASE
    mpath.write_text(json.dumps(m, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print("manifest.json -> 1.4.0")


if __name__ == "__main__":
    sys.exit(main())
