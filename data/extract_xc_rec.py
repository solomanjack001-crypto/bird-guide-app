#!/usr/bin/env python3
"""Extract (xc_id, recordist) pairs from the WorkBuddy xc_raw crawl.

Run ON QUAN'S MAC (the raw API JSONs live there):

    python3 data/extract_xc_rec.py

Reads  ~/WorkBuddy/rea-apps/bird-sound-db/xc_raw/*.json
Writes ~/WorkBuddy/rea-apps/bird-sound-db/xc_rec.csv.gz   (xc_id,rec)

The recordings.csv export dropped the recordist column; the raw API
responses still carry it. Bodhi merges this file into datapack v1.3 to
backfill calls.recordist for the ~29k selected recordings.
"""
import csv
import gzip
import json
import sys
from pathlib import Path

BASE = Path.home() / "WorkBuddy" / "rea-apps" / "bird-sound-db"
RAW = BASE / "xc_raw"
OUT = BASE / "xc_rec.csv.gz"


def main():
    files = sorted(RAW.glob("*.json"))
    if not files:
        print(f"no JSON files under {RAW}", file=sys.stderr)
        return 1
    n_files = n_rows = n_rec = 0
    seen = set()
    with gzip.open(OUT, "wt", encoding="utf-8", newline="") as f:
        w = csv.writer(f)
        w.writerow(["xc_id", "rec"])
        for p in files:
            n_files += 1
            try:
                data = json.loads(p.read_text(encoding="utf-8"))
            except Exception as e:
                print(f"skip {p.name}: {e}", file=sys.stderr)
                continue
            for rec in data.get("recordings", []):
                xc = str(rec.get("id", "")).strip()
                if not xc or xc in seen:
                    continue
                seen.add(xc)
                name = (rec.get("rec") or "").strip()
                w.writerow([xc, name])
                n_rows += 1
                if name:
                    n_rec += 1
            if n_files % 2000 == 0:
                print(f"{n_files}/{len(files)} files…", flush=True)
    print(f"done: {n_files} files, {n_rows} recordings, {n_rec} with recordist")
    print(f"wrote {OUT} ({OUT.stat().st_size/1e6:.1f} MB)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
