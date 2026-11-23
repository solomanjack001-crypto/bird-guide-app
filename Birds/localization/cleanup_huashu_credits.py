#!/usr/bin/env python3
"""One-off (2026-11-23): generate the _NOHUASHU patch block for translations.py.

Removes every huashu-bird-sticker image credit from the catalog:
- the standalone credit key is deleted outright;
- the two data-sources paragraph keys get their huashu clause segment stripped
  (key text and all 27 language values); the Android About paragraph's new zh
  key is forced to exactly match the hand-edited values/strings.xml text and
  its EN value to the hand-edited values-en text, so gen_android_strings.py
  matches and propagates the cleaned translations.
The block is APPENDED to translations.py following the _PAYWALL convention.
"""
import re, sys
sys.path.insert(0, ".")
import translations as T

SEP = "；;"

def strip_clause(s: str) -> str:
    parts = re.split(r"([；;])", s)
    segs, cur = [], ""
    for tok in parts:
        cur += tok
        if tok in SEP:
            segs.append(cur)
            cur = ""
    if cur:
        segs.append(cur)
    kept = [x for x in segs if "huashu-bird-sticker" not in x]
    out = "".join(kept)
    # If the huashu clause was the last segment, a dangling separator remains
    # before the final punctuation — tidy it.
    out = out.replace("；。", "。").replace(";.", ".").rstrip("；;")
    # If the huashu clause carried the sentence-final punctuation, restore it.
    tail = s.rstrip()[-1:]
    if tail in "。." and not out.endswith(("。", ".")):
        out += tail
    return out

# Android hand-edited About texts (post sticker-drop) — the catalog must match.
ANDROID_ZH = "分类与分布：AviList v2026（CC BY 4.0）；多语言鸟名：IOC 世界鸟类名录 v15.2（CC BY 3.0）；体型与生态：AVONET（CC BY 4.0）；录音：xeno-canto 与 iNaturalist 贡献者（各自 CC 许可，详情见每条录音）；照片：Wikimedia Commons 与 iNaturalist（各自 CC 许可）。"
import xml.etree.ElementTree as ET
en_tree = ET.parse("../../android/app/src/main/res/values-en/strings.xml")
ANDROID_EN = None
for el in en_tree.getroot():
    if el.get("name") == "profile_about_body":
        ANDROID_EN = el.text
assert ANDROID_EN and "huashu" not in ANDROID_EN

keys = [k for k in T.LANGS["en"] if "huashu" in k]
assert len(keys) == 3, keys
credit_key = "贴纸 © huashu-bird-sticker（花叔） · CC BY 4.0"
para_keys = [k for k in keys if k != credit_key]
assert len(para_keys) == 2

# Identify which paragraph is the Android About one (its stripped zh should
# equal the hand-edited Android zh).
about_old = None
for k in para_keys:
    if strip_clause(k) == ANDROID_ZH:
        about_old = k
assert about_old, [strip_clause(k) for k in para_keys]
ios_old = [k for k in para_keys if k != about_old][0]

new_key = {about_old: ANDROID_ZH, ios_old: strip_clause(ios_old)}

block = {}
for lang, table in T.LANGS.items():
    entries = {}
    for old in para_keys:
        v = table[old]
        nv = strip_clause(v)
        if lang == "en" and old == about_old:
            nv = ANDROID_EN
        assert "huashu" not in nv, (lang, nv)
        entries[new_key[old]] = nv
    block[lang] = entries

# Patch blocks key their entries by module dict NAME (EN, ZH_HANS, ...),
# not by LANGS locale code — map each LANGS table back to its global name.
name_of = {id(v): n for n, v in vars(T).items() if isinstance(v, dict)}
lines = []
lines.append("")
lines.append("")
lines.append("# 2026-11-23: huashu sticker-image credits removed. Stickers shown in the")
lines.append("# app are now Alcedo's own redraws or real photos; the huashu-bird-sticker")
lines.append("# images are no longer used (PolyForm Shield non-compete). Data credits")
lines.append("# (AviList / IOC / AVONET) are unaffected.")
lines.append("_NOHUASHU = {")
for lang, table in T.LANGS.items():
    lines.append(f"{name_of[id(table)]!r}: {block[lang]!r},")
lines.append("}")
lines.append("for _lang, _entries in _NOHUASHU.items():")
lines.append("    globals()[_lang].update(_entries)")
lines.append("for _table in list(LANGS.values()) + [ZH_HANS]:")
for old in para_keys:
    lines.append(f"    _table.pop({old!r}, None)")
lines.append(f"    _table.pop({credit_key!r}, None)")
lines.append("")

with open("translations.py", "a") as f:
    f.write("\n".join(lines))
print("appended _NOHUASHU block; new keys:")
for old, nk in new_key.items():
    print(" -", nk[:60], "...")
