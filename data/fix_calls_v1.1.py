#!/usr/bin/env python3
"""Data pack v1.1 fix: fill the missing audio URLs in the `calls` table.

What was missing in v1.0.0 (found 2026-11-17, after the backend skeleton
noted it in backend/README.md):
  * All 16 iNaturalist featured rows had file_url empty (only the
    observation page URL was stored).
  * All 3 xeno-canto picks for Oriolus chinensis (黑枕黄鹂) had file_url
    empty.

What this script does (idempotent, re-runnable):
  * Sets file_url + recordist for the 16 iNaturalist rows from the
    iNaturalist API v1 response fetched 2026-11-17 (each observation has
    exactly one sound, except Motacilla alba obs 49702836 which has two;
    the featured one is 107831.m4a, matching
    ~/workspace/your_files/xhs-birdcalls/ep01/manifest.json).
    Every sound is sound-level CC BY; all 16 URLs were HEAD-checked
    200 with an audio content-type before being written here.
  * Leaves the 3 xeno-canto Oriolus rows WITHOUT file_url on purpose:
    https://xeno-canto.org/<id>/download returns "Download disabled
    for this species" for Oriolus chinensis (verified for 1176007,
    1164729, 1143040), while the same pattern returns real MP3 audio
    for the other 15 quiz species. The download block is species-wide,
    so no other xeno-canto recording of this species can fill the gap.
    Consequence: the quiz seed's 16th entry must use the iNaturalist
    featured recording (CC BY, lunarjade) instead of xeno-canto; see
    backend/src/data/quiz_seed.json (Oriolus entry, added with v1.1).

After running: re-run build_manifest.py (version bumped to 1.1.0 there)
and re-gzip birds.sqlite, then publish as Release datapack-v1.1.
"""
import sqlite3
from pathlib import Path

BASE = Path(__file__).resolve().parent
DB = BASE / "pack" / "birds.sqlite"

# observation id -> (file_url, recordist) — iNaturalist API v1, 2026-11-17.
INAT = {
    "323714237": ("https://static.inaturalist.org/sounds/1680918.m4a?1761688203", "Lauu"),
    "400924645": ("https://static.inaturalist.org/sounds/2161561.wav?1789634192", "Hawk T."),
    "378354334": ("https://static.inaturalist.org/sounds/2057784.mp3?1783250054", "Jiao Sun (孙娇)"),
    "398695065": ("https://static.inaturalist.org/sounds/2153650.m4a?1789031406", "mami_t_t"),
    "414556315": ("https://static.inaturalist.org/sounds/2228246.mp3?1794589994", "Andrejus Gaidamavičius"),
    "390544644": ("https://static.inaturalist.org/sounds/2115587.wav?1786537730", "MIMI"),
    "412449106": ("https://static.inaturalist.org/sounds/2217533.wav?1793642687", "lunarjade"),
    "49702836": ("https://static.inaturalist.org/sounds/107831.m4a?1592234519", "Светлана Панкова"),
    "412447463": ("https://static.inaturalist.org/sounds/2217532.wav?1793642163", "lunarjade"),
    "414695762": ("https://static.inaturalist.org/sounds/2229068.mp3?1794668414", "Полина Полежанкина"),
    "412521468": ("https://static.inaturalist.org/sounds/2217975.m4a?1793668888", "IMORI MIHO"),
    "399526802": ("https://static.inaturalist.org/sounds/2156099.m4a?1789217484", "胡正恆(Jackson Hu)"),
    "414625435": ("https://static.inaturalist.org/sounds/2228742.wav?1794629137", "MIMI"),
    "414628066": ("https://static.inaturalist.org/sounds/2228747.wav?1794630513", "MIMI"),
    "310314558": ("https://static.inaturalist.org/sounds/1620315.wav?1756589443", "Jono"),
    "412770140": ("https://static.inaturalist.org/sounds/2219260.mp3?1793785437", "Михаил Голомысов"),
}


def main() -> None:
    con = sqlite3.connect(DB)
    cur = con.cursor()
    updated = 0
    for obs_id, (url, recordist) in INAT.items():
        cur.execute(
            "UPDATE calls SET file_url = ?, recordist = ? "
            "WHERE source = 'inaturalist' AND source_recording_id = ?",
            (url, recordist, obs_id),
        )
        updated += cur.rowcount
    con.commit()
    missing_inat = cur.execute(
        "SELECT COUNT(*) FROM calls WHERE source='inaturalist' "
        "AND (file_url IS NULL OR file_url='')"
    ).fetchone()[0]
    xc_oriolus = cur.execute(
        "SELECT COUNT(*) FROM calls WHERE source='xeno-canto' "
        "AND species_id='Oriolus_chinensis' "
        "AND (file_url IS NULL OR file_url='')"
    ).fetchone()[0]
    total = cur.execute("SELECT COUNT(*) FROM calls").fetchone()[0]
    con.close()
    print(f"updated iNaturalist rows: {updated}/16")
    print(f"iNaturalist rows still missing file_url: {missing_inat} (expect 0)")
    print(f"xeno-canto Oriolus rows without file_url: {xc_oriolus} "
          "(expect 3 — download disabled species-wide, by design)")
    print(f"total calls rows: {total} (expect 64)")
    assert updated == 16 and missing_inat == 0 and xc_oriolus == 3 and total == 64


if __name__ == "__main__":
    main()
