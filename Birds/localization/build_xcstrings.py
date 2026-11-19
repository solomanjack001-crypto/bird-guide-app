#!/usr/bin/env python3
"""Build Birds/Birds/Localizable.xcstrings from translations.py.

Validates that every language covers every key and that format
placeholders (%@ / %lld) match the source key in every translation
(including every plural form). Exits non-zero on any problem.
"""
import json
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from translations import LANGS, ZH_HANS  # noqa: E402

HERE = Path(__file__).parent
OUT = HERE.parent / "Birds" / "Localizable.xcstrings"
PLACEHOLDER = re.compile(r"%@|%lld")


def placeholders(s: str):
    return sorted(PLACEHOLDER.findall(s))


def unit(value):
    """One localization entry: plain string or plural-variation dict."""
    if isinstance(value, dict):
        return {
            "variations": {
                "plural": {
                    cat: {"stringUnit": {"state": "translated", "value": text}}
                    for cat, text in value.items()
                }
            }
        }
    return {"stringUnit": {"state": "translated", "value": value}}


def main():
    master = set(LANGS["en"].keys())
    problems = []

    for lang, table in LANGS.items():
        missing = master - set(table.keys())
        extra = set(table.keys()) - master
        if missing:
            problems.append(f"{lang}: missing {len(missing)} keys: {sorted(missing)[:5]}")
        if extra:
            problems.append(f"{lang}: extra keys: {sorted(extra)[:5]}")
        for key in master & set(table.keys()):
            value = table[key]
            texts = value.values() if isinstance(value, dict) else [value]
            for text in texts:
                if placeholders(text) != placeholders(key):
                    problems.append(
                        f"{lang}: placeholder mismatch for {key!r}: {text!r}")

    # zh-Hans overrides must all be real keys (explicit keys exist in EN).
    for key in ZH_HANS:
        if key not in master:
            problems.append(f"zh-Hans override for unknown key {key!r}")

    if problems:
        print("\n".join(problems))
        sys.exit(1)

    strings = {}
    for key in sorted(master):
        localizations = {
            "zh-Hans": unit(ZH_HANS.get(key, key)),
        }
        for lang, table in LANGS.items():
            localizations[lang] = unit(table[key])
        strings[key] = {
            "extractionState": "manual",
            "localizations": localizations,
        }

    catalog = {"sourceLanguage": "zh-Hans", "strings": strings, "version": "1.0"}
    OUT.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + "\n",
                   encoding="utf-8")
    print(f"OK: {len(strings)} keys x {len(LANGS) + 1} languages -> {OUT}")


if __name__ == "__main__":
    main()
