#!/usr/bin/env python3
"""Fill the calls table of birds.sqlite.

Policy (泉, 2026-11-17): personal App, no monetization planned, so calls
are matched directly WITHOUT a commercial-license gate. Every recording's
license is still stored per row plus a `commercial_ok` flag, so a future
monetization switch can filter NC/ND rows out with one query.

Sources:
1. iNaturalist picks already used in Xiaohongshu EP01 (featured, from
   ~/workspace/your_files/xhs-birdcalls/ep01/SOURCES.md, all CC BY).
2. xeno-canto API v3 via the custom.xeno-canto connector helper:
   scan pages until enough quality A/B candidates, keep top 3 by quality.
"""
import json
import sqlite3
import subprocess
import sys
from pathlib import Path

BASE = Path(__file__).resolve().parent
DB = BASE / "pack" / "birds.sqlite"
XC = Path.home() / "workspace/custom-connectors/custom.xeno-canto/bin/xc.py"

# EP01 species: (genus, epithet, fallback epithet or None)
EP01 = [
    ("Spilopelia", "chinensis", None),
    ("Pycnonotus", "sinensis", None),
    ("Passer", "montanus", None),
    ("Turdus", "mandarinus", "merula"),
    ("Motacilla", "alba", None),
    ("Upupa", "epops", None),
    ("Dendrocopos", "major", None),
    ("Pica", "serica", "pica"),
    ("Cyanopica", "cyanus", None),
    ("Acridotheres", "cristatellus", None),
    ("Dicrurus", "macrocercus", None),
    ("Phoenicurus", "auroreus", None),
    ("Oriolus", "chinensis", None),
    ("Cuculus", "canorus", None),
    ("Cuculus", "micropterus", None),
    ("Eudynamys", "scolopaceus", None),
]

# iNaturalist observation ids used in EP01 (all CC BY), keyed by species id.
INAT_EP01 = {
    "Spilopelia_chinensis": "414628066",
    "Pycnonotus_sinensis": "414625435",
    "Passer_montanus": "414695762",
    "Turdus_mandarinus": "310314558",
    "Motacilla_alba": "49702836",
    "Upupa_epops": "412770140",
    "Dendrocopos_major": "414556315",
    "Pica_serica": "399526802",
    "Cyanopica_cyanus": "398695065",
    "Acridotheres_cristatellus": "323714237",
    "Dicrurus_macrocercus": "390544644",
    "Phoenicurus_auroreus": "412521468",
    "Oriolus_chinensis": "412447463",
    "Cuculus_canorus": "400924645",
    "Cuculus_micropterus": "378354334",
    "Eudynamys_scolopaceus": "412449106",
}


def commercial(lic_url: str) -> bool:
    u = (lic_url or "").lower()
    if "creativecommons.org/licenses/" not in u:
        return False
    kind = u.split("/licenses/")[1].split("/")[0]
    return kind in ("by", "by-sa")


def lic_short(lic_url: str) -> str:
    u = (lic_url or "").lower()
    if "/licenses/" not in u:
        return lic_url or ""
    parts = u.split("/licenses/")[1].strip("/").split("/")
    return "CC " + parts[0].upper() + (" " + parts[1] if len(parts) > 1 else "")


def xc_search(gen: str, sp: str, page: int) -> dict:
    out = subprocess.run(
        [sys.executable, str(XC), "search", "--query", f"gen:{gen} sp:{sp}",
         "--per-page", "50", "--page", str(page)],
        capture_output=True, text=True, timeout=120,
    )
    if out.returncode != 0:
        raise RuntimeError(f"xc search failed {gen} {sp} p{page}: {out.stdout} {out.stderr}")
    return json.loads(out.stdout)


def main() -> None:
    con = sqlite3.connect(DB)
    cur = con.cursor()

    # 1) iNaturalist EP01 featured calls
    for sid, obs in INAT_EP01.items():
        cur.execute(
            """INSERT OR IGNORE INTO calls
               (species_id, source, source_recording_id, recordist, license,
                license_url, file_url, page_url, is_featured)
               VALUES (?,?,?,?,?,?,?,?,1)""",
            (sid, "inaturalist", obs, None, "CC BY 4.0",
             "https://creativecommons.org/licenses/by/4.0/",
             None, f"https://www.inaturalist.org/observations/{obs}"),
        )
    con.commit()
    print(f"inaturalist featured inserted: {cur.rowcount} (16 expected minus dupes)")

    # ensure commercial_ok column exists
    cols = [r[1] for r in cur.execute("PRAGMA table_info(calls)").fetchall()]
    if "commercial_ok" not in cols:
        cur.execute("ALTER TABLE calls ADD COLUMN commercial_ok INTEGER")
    cur.execute("UPDATE calls SET commercial_ok=1 WHERE source='inaturalist'")
    con.commit()

    # 2) xeno-canto matching: no license gate, best quality wins
    qrank = {"A": 0, "B": 1, "C": 2, "D": 3, "E": 4}
    report = {}
    for gen, sp, fallback in EP01:
        sid = f"{gen}_{sp}"
        cur.execute("DELETE FROM calls WHERE source='xeno-canto' AND species_id=?", (sid,))
        found, scanned, used = [], 0, []
        for epithet in [sp] + ([fallback] if fallback else []):
            page = 1
            while True:
                data = xc_search(gen, epithet, page)
                recs = data.get("recordings", [])
                scanned += len(recs)
                found.extend(recs)
                good = [r for r in found if qrank.get(r.get("q", "E"), 5) <= 1]
                if page >= int(data.get("numPages", 1)) or len(good) >= 15 or page >= 6:
                    break
                page += 1
            used.append(epithet)
            if len([r for r in found if qrank.get(r.get("q", "E"), 5) <= 1]) >= 3:
                break
        found.sort(key=lambda r: (qrank.get(r.get("q", "E"), 5),
                                  0 if r.get("type") in ("song", "call") else 1))
        top = found[:3]
        for r in top:
            length = None
            try:
                mm, ss = str(r.get("length", "")).split(":")
                length = int(mm) * 60 + float(ss)
            except Exception:
                pass
            cur.execute(
                """INSERT OR IGNORE INTO calls
                   (species_id, source, source_recording_id, recordist, license,
                    license_url, quality, call_type, length_sec, country,
                    file_url, page_url, is_featured, commercial_ok)
                   VALUES (?,?,?,?,?,?,?,?,?,?,?,?,0,?)""",
                (sid, "xeno-canto", str(r.get("id")), r.get("rec"),
                 lic_short(r.get("lic", "")), r.get("lic"), r.get("q"),
                 r.get("type"), length, r.get("cnt"), r.get("file"), r.get("url"),
                 1 if commercial(r.get("lic", "")) else 0),
            )
        con.commit()
        report[sid] = {"epithets_tried": used, "scanned": scanned,
                       "candidates": len(found), "kept": len(top),
                       "kept_licenses": [lic_short(r.get("lic", "")) for r in top]}
        print(sid, report[sid])

    total = cur.execute("SELECT COUNT(*) FROM calls").fetchone()[0]
    per_source = cur.execute(
        "SELECT source, COUNT(*) FROM calls GROUP BY source").fetchall()
    con.close()
    print("calls total:", total, "| by source:", per_source)
    (BASE / "pack" / "_calls_report.json").write_text(
        json.dumps(report, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
