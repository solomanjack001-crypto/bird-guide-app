// Datapack descriptor served by GET /v1/manifest.
// Synced by hand from data/pack/manifest.json (datapack v1.3.1, built 2026-11-18).
// When a new datapack ships: bump version, update hashes/sizes and the
// GitHub Release asset ids below (the repo is private, so the Worker
// proxies downloads from the Release with its GH_TOKEN secret; see
// GET /v1/pack/<file> in index.ts).
export const DATAPACK = {
  pack: "birds-datapack",
  version: "1.3.1",
  built: "2026-11-18",
  taxonomy: "AviList v2026",
  sqlite: {
    file: "birds.sqlite",
    size_bytes: 72331264,
    sha256: "ac3f2efadf681cf950c3ab89489ebe0210ba6e03dc48801d87fb2230de1206d2",
  },
  sqlite_gz: {
    file: "birds.sqlite.gz",
    size_bytes: 21768286,
    sha256: "06dba26848b793bb25be534c0c958fe4c2faa8e10ece0e110ad484ae27b62f5b",
  },
  github_assets: {
    sqlite_gz: 763161641,
    manifest: 763162127,
  },
  counts: {
    species: 11011,
    names: 310074,
    traits: 10423,
    conservation: 10158,
    stickers: 11011,
    subspecies: 19835,
    notes_zh: 1596,
    calls: 34707,
    sources: 8,
  },
} as const;
