#!/usr/bin/env python3
"""Build per-species full recording lists as static JSON for our own
server (tangoai.club/birds/calls/<species_id>.json).

Why static files on our server instead of live xeno-canto API calls:
the catalogue must not depend on a third-party API at runtime. The
metadata for all 981,550 XC recordings (from Quan's own crawl) is
small enough to self-host; audio stays layered (featured pick on our
mirror, the rest stream from the source URL in file_url).

Shape matches the App's BirdsAPI.RemoteCalls Decodable exactly:
{species_id, total, page: 1, pages: 1, recordings: [{xc_id, quality,
type, length_sec, country, date, recordist, license, license_url,
file_url, sono_url, page_url}]}.

Sources (data/incoming-2026-11-18/):
  recordings.csv.gz  - full XC metadata crawl (no recordist column)
  xc_rec.csv.gz      - xc_id -> recordist (from xc_raw JSONs)
Mirror set (data/incoming-2026-11-19/prototype/records.json): recordings
the prototype team downloaded to our own server; those rows carry
mirror_url (and our hosted sonogram) so playback prefers our files.

Output: ~/workspace/birds-calls-static/calls/<species_id>.json
Species with no recordings get no file (App treats 404 as "picks only").
"""
import csv
import gzip
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent
SRC = ROOT / "incoming-2026-11-18"
RECORDS_JSON = ROOT / "incoming-2026-11-19" / "prototype" / "records.json"
MIRROR_BASE = "https://tangoai.club/birds"
OUT = Path.home() / "workspace" / "birds-calls-static" / "calls"

LIC_RE = re.compile(r"licenses/([a-z-]+)/([\d.]+)", re.I)
QRANK = {"A": 0, "B": 1, "C": 2, "D": 3, "E": 4}


def license_short(url: str) -> str:
    m = LIC_RE.search(url or "")
    return f"CC {m.group(1).upper()} {m.group(2)}" if m else (url or "")


def parse_length(v: str):
    if not v:
        return None
    if ":" in v:
        mm, ss = v.split(":", 1)
        try:
            return int(mm) * 60 + float(ss)
        except ValueError:
            return None
    try:
        return float(v)
    except ValueError:
        return None


def main() -> int:
    print("loading recordists...")
    rec = {}
    with gzip.open(SRC / "xc_rec.csv.gz", "rt", encoding="utf-8") as f:
        for row in csv.reader(f):
            if row and row[0] != "xc_id":
                rec[row[0]] = row[1] if len(row) > 1 else None
    print(f"  {len(rec)} recordists")

    mirror = {}  # xc_id -> has_sono
    if RECORDS_JSON.exists():
        for items in json.loads(RECORDS_JSON.read_text(encoding="utf-8")).values():
            for r in items:
                mirror[str(r["xc"])] = bool(r.get("sono"))
    print(f"  mirror set: {len(mirror)} recordings")

    OUT.mkdir(parents=True, exist_ok=True)
    by_species: dict[str, list] = {}
    n = 0
    with gzip.open(SRC / "recordings.csv.gz", "rt", encoding="utf-8", newline="") as f:
        for row in csv.DictReader(f):
            sono_small = None
            if row.get("sono"):
                try:
                    sono_small = json.loads(row["sono"]).get("small")
                except (ValueError, AttributeError):
                    sono_small = None
            xid = row["xc_id"]
            is_mirror = xid in mirror
            item = {
                "xc_id": xid,
                "quality": row["quality"] or None,
                "type": row["sound_type"] or None,
                "length_sec": parse_length(row["length"]),
                "country": row["country"] or None,
                "date": row["date"] or None,
                "recordist": rec.get(xid),
                "license": license_short(row["license"]),
                "license_url": row["license"] or None,
                "file_url": row["file_url"] or None,
                "mirror_url": f"{MIRROR_BASE}/xc/{xid}.mp3" if is_mirror else None,
                "sono_url": (f"{MIRROR_BASE}/sono/{xid}.png" if mirror.get(xid)
                             else sono_small),
                "page_url": row["url"] or None,
            }
            by_species.setdefault(row["species_id"], []).append(item)
            n += 1
    print(f"  {n} recordings across {len(by_species)} species")

    total_bytes = 0
    for species_id, items in by_species.items():
        items.sort(key=lambda r: (
            QRANK.get(r["quality"] or "", 5),
            0 if "song" in (r["type"] or "").lower() else 1,
            -(int((r["date"] or "0000").replace("-", "")) if r["date"] else 0),
        ))
        payload = {
            "species_id": species_id,
            "total": len(items),
            "page": 1,
            "pages": 1,
            "recordings": items,
        }
        data = json.dumps(payload, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
        (OUT / f"{species_id}.json").write_bytes(data)
        total_bytes += len(data)
    print(f"wrote {len(by_species)} files, {total_bytes / 1e6:.1f} MB total")
    return 0


if __name__ == "__main__":
    sys.exit(main())
