#!/usr/bin/env python3
"""Datapack v1.3.1 prep: backfill calls.recordist for bulk xeno-canto rows.

Prerequisite: Quan runs data/extract_xc_rec.py on his Mac (it reads the
WorkBuddy xc_raw/*.json dumps) and the resulting xc_rec.csv.gz lands in
data/incoming-2026-11-18/. This script then fills recordist wherever it
is still NULL (mirror rows already got theirs from records.json in
v1.3) and bumps the manifest to 1.3.1. Publishing (Release + backend
config + Worker redeploy) stays a separate, deliberate step.
"""
import csv
import gzip
import json
import sqlite3
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent
DB = ROOT / "pack" / "birds.sqlite"
REC_CSV = ROOT / "incoming-2026-11-18" / "xc_rec.csv.gz"


def main():
    if not REC_CSV.exists():
        print(f"missing {REC_CSV} — Quan needs to run extract_xc_rec.py first")
        return 1
    con = sqlite3.connect(DB)
    cur = con.cursor()
    before = cur.execute(
        "SELECT COUNT(*) FROM calls WHERE source='xeno-canto' AND recordist IS NULL"
    ).fetchone()[0]
    print(f"XC rows missing recordist before: {before}")

    pairs = []
    with gzip.open(REC_CSV, "rt", encoding="utf-8", newline="") as f:
        for row in csv.DictReader(f):
            if row.get("rec"):
                pairs.append((row["rec"], row["xc_id"]))
    print(f"recordist pairs loaded: {len(pairs)}")
    cur.executemany(
        """UPDATE calls SET recordist = ?
           WHERE source='xeno-canto' AND source_recording_id = ? AND recordist IS NULL""",
        pairs,
    )
    print(f"rows updated: {cur.rowcount}")
    con.commit()
    after = cur.execute(
        "SELECT COUNT(*) FROM calls WHERE source='xeno-canto' AND recordist IS NULL"
    ).fetchone()[0]
    print(f"XC rows missing recordist after: {after}")
    con.close()

    mpath = ROOT / "pack" / "manifest.json"
    m = json.loads(mpath.read_text(encoding="utf-8"))
    m["version"] = "1.3.1"
    mpath.write_text(json.dumps(m, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print("manifest.json -> 1.3.1 (not yet published)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
