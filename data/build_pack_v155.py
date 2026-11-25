#!/usr/bin/env python3
"""Build datapack v1.5.5 from the v1.5.4 sqlite by applying deltas:
1. Photo fix pack round 1 (~/workspace/photo-fix-pack/manifest.csv):
   23 replacement photos / 6 species — update photos rows (author, license,
   license_url, page_url, width, height). The image files themselves are
   uploaded to COS photos/<species>/<file> in the same release, so credits
   and content change together (never hot-swap COS alone).
2. Delete the 'huashu-sticker' row from sources (license was misrecorded as
   CC BY 4.0; the sticker images were dropped from the product 2026-11-23).
   The 'huashu-fieldguide' CC BY-SA row stays.
Publish: gzip the sqlite, write pack manifest.json (version 1.5.5), upload
both to tangoai.club/birds/pack/.
"""
import csv, sqlite3, sys
src, dst = sys.argv[1], sys.argv[2]
import shutil; shutil.copy2(src, dst)
db = sqlite3.connect(dst)
rows = list(csv.DictReader(open('/home/hatch/workspace/photo-fix-pack/manifest.csv')))
total = 0
for r in rows:
    cur = db.execute("""update photos set author=?, license=?, license_url=?, page_url=?, width=?, height=?
                        where species_id=? and file=?""",
                     (r['author'], r['license'], r['license_url'], r['page_url'],
                      int(r['width']), int(r['height']), r['species_id'], r['file']))
    total += cur.rowcount
assert total == 23, total
db.execute("delete from sources where source_id='huashu-sticker'")
db.commit()
assert db.execute("PRAGMA integrity_check").fetchone()[0] == 'ok'
print("v1.5.5 built: 23 photo rows updated, huashu-sticker source removed")
