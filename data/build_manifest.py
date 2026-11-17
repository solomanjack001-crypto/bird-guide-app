#!/usr/bin/env python3
"""Generate manifest.json + licenses.csv for the data pack from birds.sqlite."""
import csv
import json
import sqlite3
from datetime import date
from pathlib import Path

BASE = Path(__file__).resolve().parent
PACK = BASE / "pack"
DB = PACK / "birds.sqlite"


def main() -> None:
    con = sqlite3.connect(DB)
    cur = con.cursor()
    counts = {}
    for t in ["species", "names", "traits", "conservation", "stickers",
              "subspecies", "notes_zh", "calls", "sources"]:
        counts[t] = cur.execute(f"SELECT COUNT(*) FROM {t}").fetchone()[0]
    calls_by_source = dict(cur.execute(
        "SELECT source, COUNT(*) FROM calls GROUP BY source").fetchall())
    species_with_calls = cur.execute(
        "SELECT COUNT(DISTINCT species_id) FROM calls").fetchone()[0]
    sources = cur.execute(
        "SELECT source_id, name, kind, license, attribution, url FROM sources").fetchall()
    con.close()

    manifest = {
        "pack": "birds-datapack",
        "version": "1.0.0",
        "built": date.today().isoformat(),
        "taxonomy": "AviList v2026",
        "upstream": {
            "huashu-bird-sticker": "2.3.6",
            "xeno-canto": "API v3",
            "inaturalist": "public API (EP01 picks)",
        },
        "files": ["birds.sqlite", "manifest.json", "licenses.csv"],
        "counts": counts,
        "calls_by_source": calls_by_source,
        "species_with_calls": species_with_calls,
        "sticker_delivery": "CDN on demand (jsDelivr), not bundled",
        "license_policy": "calls: no commercial gate (personal app, 2026-11-17 decision); license recorded per recording with commercial_ok flag",
        "sources": [
            {"id": s[0], "name": s[1], "kind": s[2], "license": s[3],
             "attribution": s[4], "url": s[5]} for s in sources
        ],
    }
    (PACK / "manifest.json").write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2))

    con = sqlite3.connect(DB)
    cur = con.cursor()
    rows = cur.execute(
        """SELECT c.species_id, s.name_zh, s.scientific_name, c.source,
                  c.source_recording_id, c.recordist, c.license, c.license_url,
                  c.page_url
           FROM calls c LEFT JOIN species s ON s.id = c.species_id
           ORDER BY c.species_id, c.source""").fetchall()
    con.close()
    with open(PACK / "licenses.csv", "w", newline="", encoding="utf-8-sig") as f:
        w = csv.writer(f)
        w.writerow(["species_id", "name_zh", "scientific_name", "source",
                    "recording_id", "recordist", "license", "license_url", "page_url"])
        w.writerows(rows)
    print(json.dumps(counts, ensure_ascii=False), "| calls rows in licenses.csv:", len(rows))


if __name__ == "__main__":
    main()
