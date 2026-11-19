#!/usr/bin/env python3
"""Photo layer for Birds: up to 5 openly-licensed photos per species.

Sources, in order:
  1. Wikimedia Commons - curated photos. Resolved through the
     species' Wikidata entity (pack carries QIDs for 10,757 species):
     P18 main image first, then the Commons category (P373) files.
  2. iNaturalist - research-grade observations with CC-licensed
     photos only (all-rights-reserved excluded), vote-ordered.

Every photo records author + license + source page for attribution
(same compliance pattern as the recordings). Downloads are the
1024px renditions, stored at
  ~/workspace/birds-photos/photos/<species_id>/<n>.<ext>
with metadata in ~/workspace/birds-photos/photos_index.json.

Resumable: progress lives in birds-photos/done.json (species_id ->
photo count, 0 allowed); rerunning skips finished species.

Usage:
  build_photos.py --pilot 30        # first N species of the pilot mix
  build_photos.py                   # full run (all unfinished species)
  build_photos.py --species Parus_major,Pica_serica
"""
import argparse
import html
import json
import re
import sqlite3
import sys
import time
import urllib.parse
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent
DB = ROOT / "pack" / "birds.sqlite"
OUT = Path.home() / "workspace" / "birds-photos"
PHOTOS = OUT / "photos"
INDEX = OUT / "photos_index.json"
DONE = OUT / "done.json"
UA = "BirdsGuideApp/0.1 (photo layer builder; contact solomanjack001@gmail.com)"
PER_SPECIES = 5
BAD_NAME = re.compile(
    r"map|range|distribution|locator|\.svg|diagram|logo|sound|"
    r"phylogen|chart|graph|migration|breeding.?range", re.I)
CC_OK = ("cc by", "cc0", "public domain", "pd-")

session = urllib.request.build_opener()


def fetch_json(url: str, tries: int = 3):
    for i in range(tries):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": UA})
            with session.open(req, timeout=30) as r:
                return json.loads(r.read().decode("utf-8"))
        except Exception:
            if i == tries - 1:
                return None
            time.sleep(1.5 * (i + 1))
    return None


def strip_html(s: str) -> str:
    s = re.sub(r"<[^>]+>", " ", s or "")
    return re.sub(r"\s+", " ", html.unescape(s)).strip()


# ---------------------------------------------------------------- Commons
def wikidata_batch(qids):
    """QID -> {category, image, commons_page} via wbgetentities (50/call)."""
    out = {}
    for i in range(0, len(qids), 50):
        chunk = [q for q in qids[i:i + 50] if q]
        if not chunk:
            continue
        url = ("https://www.wikidata.org/w/api.php?action=wbgetentities"
               f"&ids={'|'.join(chunk)}&props=claims|sitelinks"
               "&format=json&formatversion=2")
        d = fetch_json(url)
        if d:
            for qid, ent in (d.get("entities") or {}).items():
                claims = ent.get("claims") or {}
                cat = None
                if claims.get("P373"):
                    cat = claims["P373"][0]["mainsnak"]["datavalue"]["value"]
                img = None
                if claims.get("P18"):
                    img = claims["P18"][0]["mainsnak"]["datavalue"]["value"]
                page = None
                sl = (ent.get("sitelinks") or {}).get("commonswiki") or {}
                page = sl.get("title")
                out[qid] = {"category": cat, "image": img, "page": page}
        time.sleep(0.3)
    return out


def commons_imageinfo(titles):
    """File titles -> usable photo dicts (license-filtered)."""
    if not titles:
        return []
    url = ("https://commons.wikimedia.org/w/api.php?action=query"
           f"&titles={'|'.join(urllib.parse.quote(t) for t in titles)}"
           "&prop=imageinfo&iiprop=url|size|mime|extmetadata"
           "&iiurlwidth=1024&format=json&formatversion=2")
    d = fetch_json(url)
    photos = []
    for page in ((d or {}).get("query") or {}).get("pages") or []:
        ii = (page.get("imageinfo") or [{}])[0]
        if ii.get("mime") not in ("image/jpeg", "image/png"):
            continue
        if (ii.get("width") or 0) < 600:
            continue
        em = ii.get("extmetadata") or {}
        lic = ((em.get("LicenseShortName") or {}).get("value") or "")
        if not lic.lower().startswith(CC_OK):
            continue
        photos.append({
            "source": "wikimedia-commons",
            "url": ii.get("thumburl") or ii.get("url"),
            "page_url": ii.get("descriptionurl"),
            "author": strip_html((em.get("Artist") or {}).get("value") or ""),
            "license": lic,
            "license_url": (em.get("LicenseUrl") or {}).get("value"),
            "width": ii.get("thumbwidth"),
            "height": ii.get("thumbheight"),
            "_orig_w": ii.get("width") or 0,
            "_title": page.get("title") or "",
        })
    return photos


def commons_photos(wd, sci_name):
    picks = []
    seen = set()

    def add(photo):
        key = photo["page_url"]
        if key and key not in seen:
            seen.add(key)
            picks.append(photo)

    if wd.get("image"):
        for p in commons_imageinfo([f"File:{wd['image']}"]):
            add(p)
    if len(picks) < PER_SPECIES and wd.get("category"):
        url = ("https://commons.wikimedia.org/w/api.php?action=query"
               "&list=categorymembers&cmtype=file&cmlimit=60"
               f"&cmtitle={urllib.parse.quote('Category:' + wd['category'])}"
               "&format=json&formatversion=2")
        d = fetch_json(url)
        titles = [m["title"] for m in ((d or {}).get("query") or {}).get("categorymembers") or []
                  if not BAD_NAME.search(m.get("title") or "")]
        cands = commons_imageinfo(titles[:40])
        cands.sort(key=lambda p: -p["_orig_w"])
        for p in cands:
            add(p)
            if len(picks) >= PER_SPECIES:
                break
    return picks[:PER_SPECIES]


# ------------------------------------------------------------- iNaturalist
INAT_LIC = {
    "cc0": ("CC0 1.0", "https://creativecommons.org/publicdomain/zero/1.0/"),
    "cc-by": ("CC BY 4.0", "https://creativecommons.org/licenses/by/4.0/"),
    "cc-by-nc": ("CC BY-NC 4.0", "https://creativecommons.org/licenses/by-nc/4.0/"),
    "cc-by-sa": ("CC BY-SA 4.0", "https://creativecommons.org/licenses/by-sa/4.0/"),
    "cc-by-nc-sa": ("CC BY-NC-SA 4.0", "https://creativecommons.org/licenses/by-nc-sa/4.0/"),
    "cc-by-nd": ("CC BY-ND 4.0", "https://creativecommons.org/licenses/by-nd/4.0/"),
    "cc-by-nc-nd": ("CC BY-NC-ND 4.0", "https://creativecommons.org/licenses/by-nc-nd/4.0/"),
}


def inat_photos(sci_name, need):
    q = urllib.parse.urlencode({
        "taxon_name": sci_name,
        "quality_grade": "research",
        "photos": "true",
        "per_page": 15,
        "order_by": "votes",
    })
    d = fetch_json(f"https://api.inaturalist.org/v1/observations?{q}")
    picks = []
    for obs in (d or {}).get("results") or []:
        for ph in obs.get("photos") or []:
            code = (ph.get("license_code") or "").lower()
            if code not in INAT_LIC:
                continue
            url = ph.get("url") or ""
            large = re.sub(r"/(square|small|medium|thumb)\.", "/large.", url)
            lic_name, lic_url = INAT_LIC[code]
            dims = ph.get("original_dimensions") or {}
            w, h = dims.get("width") or 0, dims.get("height") or 0
            scale = min(1.0, 1024 / w) if w else 1.0
            picks.append({
                "source": "inaturalist",
                "url": large,
                "page_url": f"https://www.inaturalist.org/observations/{obs.get('id')}",
                "author": strip_html(ph.get("attribution") or ""),
                "license": lic_name,
                "license_url": lic_url,
                "width": int(w * scale) if w else None,
                "height": int(h * scale) if h else None,
            })
            break  # one photo per observation
        if len(picks) >= need:
            break
    time.sleep(0.4)
    return picks


# --------------------------------------------------------------- download
def download(photo, dest_base: Path):
    url = photo["url"]
    if not url:
        return None
    ext = ".png" if url.lower().split("?")[0].endswith(".png") else ".jpg"
    dest = dest_base.with_suffix(ext)
    try:
        req = urllib.request.Request(url, headers={"User-Agent": UA})
        with session.open(req, timeout=45) as r:
            data = r.read()
            ctype = r.headers.get_content_type()
        if not ctype.startswith("image/") or len(data) < 15000:
            return None
        dest.parent.mkdir(parents=True, exist_ok=True)
        dest.write_bytes(data)
        return dest.name, len(data)
    except Exception:
        return None


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--pilot", type=int, default=0)
    ap.add_argument("--species", default="")
    args = ap.parse_args()

    OUT.mkdir(parents=True, exist_ok=True)
    PHOTOS.mkdir(parents=True, exist_ok=True)
    done = json.loads(DONE.read_text()) if DONE.exists() else {}
    index = json.loads(INDEX.read_text()) if INDEX.exists() else {}

    con = sqlite3.connect(DB)
    rows = con.execute(
        "SELECT id, name_en, wikidata FROM species ORDER BY seq").fetchall()
    if args.species:
        want = set(args.species.split(","))
        rows = [r for r in rows if r[0] in want]
    elif args.pilot:
        rows = rows[:args.pilot]
    todo = [r for r in rows if r[0] not in done]
    print(f"species total {len(rows)}, already done {len(rows) - len(todo)}, todo {len(todo)}")

    wd_map = wikidata_batch([r[2] for r in todo if r[2]])
    print(f"wikidata resolved for {len(wd_map)} species")

    total_bytes = 0
    for n, (sid, _en, qid) in enumerate(todo, 1):
        sci = sid.replace("_", " ")
        picks = []
        wd = wd_map.get(qid or "")
        if wd:
            try:
                picks = commons_photos(wd, sci)
            except Exception as e:
                print(f"  commons failed {sid}: {e}")
        if len(picks) < PER_SPECIES:
            try:
                picks += inat_photos(sci, PER_SPECIES - len(picks))
            except Exception as e:
                print(f"  inat failed {sid}: {e}")
        # download in parallel
        results = []
        with ThreadPoolExecutor(max_workers=4) as ex:
            futs = {ex.submit(download, p, PHOTOS / sid / str(i + 1)): (i, p)
                    for i, p in enumerate(picks)}
            for fut, (i, p) in futs.items():
                got = fut.result()
                if got:
                    fname, size = got
                    total_bytes += size
                    p = {k: v for k, v in p.items() if not k.startswith("_")}
                    p["file"] = f"{sid}/{fname}"
                    results.append((i, p))
        results.sort(key=lambda t: t[0])
        final = [p for _i, p in results]
        if final:
            index[sid] = final
        done[sid] = len(final)
        # Checkpoint after every species: a VM restart loses at most
        # the species in flight (its files are simply re-downloaded).
        DONE.write_text(json.dumps(done))
        INDEX.write_text(json.dumps(index, ensure_ascii=False))
        if n % 20 == 0 or args.pilot or args.species:
            print(f"[{n}/{len(todo)}] {sid}: {len(final)} photos", flush=True)
    DONE.write_text(json.dumps(done))
    INDEX.write_text(json.dumps(index, ensure_ascii=False))
    have = sum(1 for v in done.values() if v > 0)
    print(f"DONE: {have} species with photos, {sum(done.values())} photos, "
          f"{total_bytes / 1e6:.1f} MB this run")
    return 0


if __name__ == "__main__":
    sys.exit(main())
