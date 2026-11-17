#!/usr/bin/env python3
"""Build Birds App data pack v1 (our unified resource).

Inputs (data/raw/huashu/): species.json (huashu-bird-sticker v2.3.6),
field-guide.zh-Hans.json. Calls are added by build_calls.py.

Outputs (data/pack/): birds.sqlite, manifest.json, licenses.csv

Unification rules:
- Primary key = sticker library id (Genus_species), taxonomy AviList v2026.
- Every field group keeps its upstream source in the `sources` table and in
  per-table source columns, so the App attribution page can be generated.
"""
import csv
import json
import sqlite3
from pathlib import Path

BASE = Path(__file__).resolve().parent
RAW = BASE / "raw" / "huashu"
PACK = BASE / "pack"
PACK.mkdir(parents=True, exist_ok=True)

CDN = "https://cdn.jsdelivr.net/gh/alchaincyf/huashu-bird-sticker@main/"

SOURCES = [
    # id, name, kind, license, attribution, url, notes
    ("avilist", "AviList v2026 (AviList Core Team)", "taxonomy/names-en/range/ids",
     "CC BY 4.0", "AviList: The Global Avian Checklist, v2026. https://doi.org/10.2173/avilist.v2026",
     "https://www.avilist.org", "分类、英文名、分布文本、eBird/Avibase 编号、保护等级(IUCN via BirdLife)"),
    ("ioc", "IOC World Bird List v15.2 multilingual names", "names",
     "CC BY 3.0", "IOC World Bird List v15.2, Gill, Donsker & Rasmussen (Eds)",
     "https://www.worldbirdnames.org", "43 种语言鸟名（含中文名主要来源）与分布中文译文"),
    ("avonet", "AVONET (Tobias et al. 2022, Ecology Letters)", "traits",
     "CC BY 4.0", "AVONET database, Tobias et al. 2022, Ecology Letters",
     "https://doi.org/10.1111/ele.13898", "体重/翼长等体型测量与生态（栖息地/迁徙/食性）"),
    ("wikidata", "Wikidata", "ids", "CC0", "Wikidata (CC0)",
     "https://www.wikidata.org", "跨库编号对照（Wikidata/GBIF/iNaturalist）"),
    ("huashu-sticker", "huashu-bird-sticker（花叔）", "illustration",
     "CC BY 4.0", "Illustration: Bird Album / huashu-bird-sticker, CC BY 4.0",
     "https://github.com/alchaincyf/huashu-bird-sticker", "AI 白边贴纸，每种一张；数据整理 MIT"),
    ("huashu-fieldguide", "huashu-bird-sticker 中文辨识笔记", "notes-zh",
     "CC BY-SA 4.0", "中文辨识笔记 © huashu-bird-sticker, CC BY-SA 4.0（依据维基百科等改写）",
     "https://github.com/alchaincyf/huashu-bird-sticker", "1,596 种中文野外辨识笔记，basedOn 逐条保留"),
    ("xeno-canto", "xeno-canto", "audio",
     "per-recording CC", "Recordings © their recordists, via xeno-canto.org (per-recording license)",
     "https://xeno-canto.org", "鸟叫声主源；逐条只收 CC BY / CC BY-SA"),
    ("inaturalist", "iNaturalist", "audio",
     "per-recording CC", "Recordings © their recordists, via iNaturalist (per-recording license)",
     "https://www.inaturalist.org", "鸟叫声补充源；逐条只收 CC BY / CC BY-SA"),
]

SCHEMA = """
CREATE TABLE sources (
  source_id TEXT PRIMARY KEY, name TEXT, kind TEXT, license TEXT,
  attribution TEXT, url TEXT, notes TEXT
);
CREATE TABLE species (
  id TEXT PRIMARY KEY,
  scientific_name TEXT NOT NULL, authority TEXT,
  seq INTEGER,
  order_en TEXT, family_en TEXT, family_english TEXT, genus TEXT,
  order_zh TEXT, family_zh TEXT, pinyin TEXT, wikipedia_zh TEXT,
  name_en TEXT, name_zh TEXT, name_zht TEXT,
  ebird TEXT, avibase TEXT, wikidata TEXT, gbif TEXT, inaturalist INTEGER,
  range_text TEXT, range_zh TEXT, range_breeding_region TEXT, range_breeding TEXT,
  taxon_concept TEXT,
  source_taxonomy TEXT DEFAULT 'avilist'
);
CREATE TABLE names (
  species_id TEXT NOT NULL, lang TEXT NOT NULL, name TEXT NOT NULL,
  source TEXT, PRIMARY KEY (species_id, lang)
);
CREATE TABLE traits (
  species_id TEXT PRIMARY KEY,
  mass_g REAL, wing_mm REAL, tail_mm REAL, tarsus_mm REAL,
  beak_culmen_mm REAL, beak_width_mm REAL, beak_depth_mm REAL,
  hand_wing_index REAL,
  habitat TEXT, habitat_density INTEGER, migration TEXT,
  trophic_level TEXT, trophic_niche TEXT, primary_lifestyle TEXT,
  source TEXT DEFAULT 'avonet'
);
CREATE TABLE conservation (
  species_id TEXT PRIMARY KEY, iucn TEXT, cites TEXT, china_protection TEXT,
  source TEXT
);
CREATE TABLE stickers (
  species_id TEXT PRIMARY KEY, file TEXT, cdn_url TEXT,
  license TEXT, review_score INTEGER, meets_quality_bar INTEGER,
  reference_type TEXT, reference_page TEXT, reference_author TEXT, reference_license TEXT,
  source TEXT DEFAULT 'huashu-sticker'
);
CREATE TABLE subspecies (
  species_id TEXT NOT NULL, name TEXT, authority TEXT, range_text TEXT
);
CREATE TABLE notes_zh (
  species_id TEXT PRIMARY KEY, impression TEXT, marks TEXT, sex_age TEXT,
  fun_fact TEXT, based_on TEXT, source TEXT DEFAULT 'huashu-fieldguide',
  license TEXT DEFAULT 'CC BY-SA 4.0'
);
CREATE TABLE calls (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  species_id TEXT NOT NULL,
  source TEXT NOT NULL,               -- xeno-canto / inaturalist
  source_recording_id TEXT NOT NULL,
  recordist TEXT, license TEXT, license_url TEXT,
  quality TEXT, call_type TEXT, length_sec REAL, country TEXT,
  file_url TEXT, page_url TEXT,
  is_featured INTEGER DEFAULT 0,
  UNIQUE (source, source_recording_id)
);
CREATE INDEX idx_names_name ON names(name);
CREATE INDEX idx_species_zh ON species(name_zh);
CREATE INDEX idx_species_en ON species(name_en);
CREATE INDEX idx_species_sci ON species(scientific_name);
CREATE INDEX idx_calls_species ON calls(species_id);
"""


def scalar(v):
    if isinstance(v, list):
        return v[0] if v else None
    if isinstance(v, dict):
        return json.dumps(v, ensure_ascii=False)
    return v


def main() -> None:
    data = json.loads((RAW / "species.json").read_text(encoding="utf-8"))
    fg = json.loads((RAW / "field-guide.zh-Hans.json").read_text(encoding="utf-8"))
    species = data["species"]
    print(f"species.json v{data['version']} taxonomy={data['taxonomy']} count={len(species)}")

    db_path = PACK / "birds.sqlite"
    if db_path.exists():
        db_path.unlink()
    con = sqlite3.connect(db_path)
    con.executescript(SCHEMA)
    cur = con.cursor()
    cur.executemany("INSERT INTO sources VALUES (?,?,?,?,?,?,?)", SOURCES)

    n_names = 0
    for s in species:
        tax = s.get("taxonomy", {})
        zh = s.get("zh", {})
        names = s.get("names", {})
        ids = s.get("ids", {})
        rng = s.get("range", {})
        cur.execute(
            """INSERT INTO species (id, scientific_name, authority, seq, order_en,
             family_en, family_english, genus, order_zh, family_zh, pinyin,
             wikipedia_zh, name_en, name_zh, name_zht, ebird, avibase, wikidata,
             gbif, inaturalist, range_text, range_zh, range_breeding_region,
             range_breeding, taxon_concept, source_taxonomy)
             VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)""",
            (
                s["id"], s.get("scientificName"), s.get("authority"), tax.get("seq"),
                tax.get("order"), tax.get("family"), tax.get("familyEnglish"), tax.get("genus"),
                zh.get("order"), zh.get("family"), zh.get("pinyin"), zh.get("wikipedia"),
                names.get("en"), names.get("zh-Hans"), names.get("zh-Hant"),
                scalar(ids.get("ebird")), scalar(ids.get("avibase")),
                scalar(ids.get("wikidata")), scalar(ids.get("gbif")),
                scalar(ids.get("inaturalist")),
                rng.get("text"), rng.get("zh-Hans"),
                (rng.get("ioc") or {}).get("breedingRegion"),
                (rng.get("ioc") or {}).get("breeding"),
                s.get("taxonConcept"), "avilist",
            ),
        )
        for lang, nm in names.items():
            if nm:
                src = "avilist" if lang == "en" else "ioc"
                cur.execute("INSERT OR IGNORE INTO names VALUES (?,?,?,?)",
                            (s["id"], lang, nm, src))
                n_names += 1
        tr = s.get("traits") or {}
        if tr:
            cur.execute(
                "INSERT OR IGNORE INTO traits VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)",
                (s["id"], tr.get("massG"), tr.get("wingMm"), tr.get("tailMm"),
                 tr.get("tarsusMm"), tr.get("beakCulmenMm"), tr.get("beakWidthMm"),
                 tr.get("beakDepthMm"), tr.get("handWingIndex"), tr.get("habitat"),
                 tr.get("habitatDensity"), tr.get("migration"), tr.get("trophicLevel"),
                 tr.get("trophicNiche"), tr.get("primaryLifestyle"), "avonet"),
            )
        cons = s.get("conservation") or {}
        if cons:
            srcs = cons.get("sources") or {}
            cur.execute(
                "INSERT OR IGNORE INTO conservation VALUES (?,?,?,?,?)",
                (s["id"], cons.get("iucn"), cons.get("cites"),
                 cons.get("chinaProtection"),
                 "; ".join(f"{k}: {v}" for k, v in srcs.items()) or "avilist"),
            )
        st = s.get("sticker") or {}
        if st:
            ref = st.get("reference") or {}
            cur.execute(
                "INSERT OR IGNORE INTO stickers VALUES (?,?,?,?,?,?,?,?,?,?,?)",
                (s["id"], st.get("file"),
                 (CDN + st["file"]) if st.get("file") else None,
                 st.get("license"), st.get("reviewScore"),
                 1 if st.get("meetsQualityBar") else 0,
                 ref.get("type"), ref.get("page"), ref.get("author"),
                 ref.get("license"), "huashu-sticker"),
            )
        for sub in s.get("subspecies") or []:
            cur.execute("INSERT INTO subspecies VALUES (?,?,?,?)",
                        (s["id"], sub.get("name"), sub.get("authority"), sub.get("range")))

    fg_species = fg.get("species", {})
    for sid, note in fg_species.items():
        cur.execute(
            "INSERT OR IGNORE INTO notes_zh VALUES (?,?,?,?,?,?,?,?)",
            (sid, note.get("impression"),
             json.dumps(note.get("marks", []), ensure_ascii=False),
             note.get("sexAge"), note.get("funFact"), note.get("basedOn"),
             "huashu-fieldguide", fg.get("license", "CC BY-SA 4.0")),
        )
    con.commit()

    stats = {}
    for t in ["species", "names", "traits", "conservation", "stickers",
              "subspecies", "notes_zh", "sources"]:
        stats[t] = cur.execute(f"SELECT COUNT(*) FROM {t}").fetchone()[0]
    stats["species_with_zh_name"] = cur.execute(
        "SELECT COUNT(*) FROM species WHERE name_zh IS NOT NULL AND name_zh != ''").fetchone()[0]
    stats["orders"] = cur.execute("SELECT COUNT(DISTINCT order_en) FROM species").fetchone()[0]
    stats["families"] = cur.execute("SELECT COUNT(DISTINCT family_en) FROM species").fetchone()[0]
    con.close()
    print(json.dumps(stats, ensure_ascii=False, indent=2))
    (PACK / "_build_stats.json").write_text(json.dumps(stats, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
