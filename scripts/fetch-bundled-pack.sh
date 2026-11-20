#!/usr/bin/env bash
# Fetches the current datapack from tangoai.club and stages it as the
# apps' bundled seed. The seed files are gitignored — the ~22 MB gz
# never enters git; every dev machine / CI fetches its own copy here.
# The apps fall back to the classic first-launch download when the
# seed is absent, so skipping this step never breaks a build.
#
# Usage: scripts/fetch-bundled-pack.sh [ios|android|all]   (default: all)
set -euo pipefail
cd "$(dirname "$0")/.."
BASE="https://tangoai.club/birds/pack"
which="${1:-all}"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

curl -fsSL "$BASE/manifest.json" -o "$tmp/manifest.json"
curl -fsSL "$BASE/birds.sqlite.gz" -o "$tmp/birds.sqlite.gz"
python3 - "$tmp" <<'PYEOF'
import json, hashlib, sys, os
tmp = sys.argv[1]
m = json.load(open(os.path.join(tmp, "manifest.json")))
gz = open(os.path.join(tmp, "birds.sqlite.gz"), "rb").read()
gz_sha = hashlib.sha256(gz).hexdigest()
assert gz_sha == m["sqlite_gz"]["sha256"], \
    f"gz sha mismatch: {gz_sha} != {m['sqlite_gz']['sha256']}"
meta = {"version": m["version"], "sqlite_sha256": m["sqlite"]["sha256"]}
with open(os.path.join(tmp, "bundled-pack.json"), "w") as f:
    json.dump(meta, f, indent=2)
print("bundled pack", m["version"], "- gz sha256 verified")
PYEOF

stage() {
  mkdir -p "$1"
  cp "$tmp/birds.sqlite.gz" "$1/birds.sqlite.gz"
  cp "$tmp/bundled-pack.json" "$1/bundled-pack.json"
  echo "staged -> $1"
}
case "$which" in
  ios)     stage "Birds/Birds" ;;
  android) stage "android/app/src/main/assets" ;;
  all)     stage "Birds/Birds"; stage "android/app/src/main/assets" ;;
  *) echo "usage: $0 [ios|android|all]" >&2; exit 2 ;;
esac
