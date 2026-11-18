#!/usr/bin/env python3
"""Datapack v1.2: expand the calls table from Quan's WorkBuddy xeno-canto
crawl (incoming-2026-11-18/recordings.csv.gz, 981,550 recordings).

Selection: per species up to 3 recordings, ranked by
  quality (A>B>C>D>E>unscored) -> song-type first -> newest date.
Existing v1.1 rows (16 featured species, incl. iNaturalist picks) are kept
untouched; xeno-canto ids already present are skipped.

The crawl CSV has no recordist column, so recordist stays NULL for bulk
rows (attribution lives on the linked xeno-canto page). License is stored
both as a short name and as the CC URL, with commercial_ok derived from
the NC/ND flags, per the 2026-11-17 license policy.
"""
import csv
import gzip
import json
import re
import sqlite3
import sys
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parent
DB = ROOT / "pack" / "birds.sqlite"
CSV_GZ = ROOT / "incoming-2026-11-18" / "recordings.csv.gz"
PER_SPECIES = 3

QUALITY_RANK = {"A": 0, "B": 1, "C": 2, "D": 3, "E": 4}


def parse_length(text: str):
    if not text:
        return None
    parts = text.strip().split(":")
    try:
        nums = [float(p) for p in parts]
    except ValueError:
        return None
    total = 0.0
    for n in nums:
        total = total * 60 + n
    return total


def license_short(url: str):
    """https://creativecommons.org/licenses/by-nc-sa/4.0/ -> CC BY-NC-SA 4.0"""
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

    cols = [r[1] for r in cur.execute("PRAGMA table_info(calls)")]
    if "recorded_date" not in cols:
        cur.execute("ALTER TABLE calls ADD COLUMN recorded_date TEXT")
        print("added calls.recorded_date")

    species_ids = {r[0] for r in cur.execute("SELECT id FROM species")}
    existing_xc = {r[0] for r in cur.execute(
        "SELECT source_recording_id FROM calls WHERE source='xeno-canto'")}
    print(f"species={len(species_ids)} existing_xc={len(existing_xc)}")

    # Stream the crawl, keep a bounded candidate list per species.
    best = defaultdict(list)
    total = 0
    with gzip.open(CSV_GZ, "rt", encoding="utf-8", newline="") as f:
        for row in csv.DictReader(f):
            total += 1
            sid = row["species_id"]
            if sid not in species_ids or row["xc_id"] in existing_xc:
                continue
            q = QUALITY_RANK.get((row["quality"] or "").strip(), 5)
            song = 0 if "song" in (row["sound_type"] or "") else 1
            # Sort key: quality asc, song first, date desc (negated via reverse trick:
            # store date as-is and sort with a tuple using a descending wrapper)
            best[sid].append((q, song, row["date"] or "", row))
            if len(best[sid]) > 12:  # bound memory; plenty for a top-3 pick
                lst = best[sid]
                lst.sort(key=lambda t: (t[0], t[1]))
                # keep best 12 by (quality, song), date handled in final pass
                best[sid] = lst[:12]
    print(f"crawled rows={total}, species with candidates={len(best)}")

    inserted = 0
    per_species_counts = []
    rows = []
    for sid, cands in best.items():
        # Final rank: quality asc, song first, date desc
        cands.sort(key=lambda t: t[2], reverse=True)          # date desc (stable)
        cands.sort(key=lambda t: (t[0], t[1]))                  # quality, song (stable)
        picks = cands[:PER_SPECIES]
        per_species_counts.append(len(picks))
        for _, _, _, row in picks:
            lic_name, commercial_ok = license_short(row["license"] or "")
            rows.append((
                sid,
                "xeno-canto",
                row["xc_id"],
                None,  # recordist not present in the crawl CSV
                lic_name,
                row["license"] or None,
                (row["quality"] or "").strip() or None,
                (row["sound_type"] or "").strip() or None,
                parse_length(row["length"] or ""),
                (row["country"] or "").strip() or None,
                (row["file_url"] or "").strip() or None,
                (row["url"] or "").strip() or None,
                0,
                commercial_ok,
                (row["date"] or "").strip() or None,
            ))
    cur.executemany(
        """INSERT OR IGNORE INTO calls
           (species_id, source, source_recording_id, recordist, license,
            license_url, quality, call_type, length_sec, country, file_url,
            page_url, is_featured, commercial_ok, recorded_date)
           VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)""",
        rows,
    )
    inserted = cur.rowcount
    con.commit()

    n_calls = cur.execute("SELECT COUNT(*) FROM calls").fetchone()[0]
    n_species = cur.execute("SELECT COUNT(DISTINCT species_id) FROM calls").fetchone()[0]
    by_source = dict(cur.execute("SELECT source, COUNT(*) FROM calls GROUP BY source"))
    print(f"inserted={inserted} total_calls={n_calls} species_with_calls={n_species}")
    print(f"by_source={by_source}")
    con.close()

    # Update manifest.json
    mpath = ROOT / "pack" / "manifest.json"
    m = json.loads(mpath.read_text(encoding="utf-8"))
    m["version"] = "1.2.0"
    m["built"] = "2026-11-18"
    m["counts"]["calls"] = n_calls
    m["calls_by_source"] = by_source
    m["species_with_calls"] = n_species
    mpath.write_text(json.dumps(m, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print("manifest.json -> 1.2.0")


if __name__ == "__main__":
    sys.exit(main())
