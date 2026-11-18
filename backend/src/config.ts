// Datapack descriptor served by GET /v1/manifest.
// Synced by hand from data/pack/manifest.json (datapack v1.2.0, built 2026-11-18).
// When a new datapack ships: bump version, update hashes/sizes and the
// GitHub Release asset ids below (the repo is private, so the Worker
// proxies downloads from the Release with its GH_TOKEN secret; see
// GET /v1/pack/<file> in index.ts).
export const DATAPACK = {
  pack: "birds-datapack",
  version: "1.2.0",
  built: "2026-11-18",
  taxonomy: "AviList v2026",
  sqlite: {
    file: "birds.sqlite",
    size_bytes: 66531328,
    sha256: "d4e0b21dc24d8be4938bcca41ea5c4a7dbc23fb534f3559102d529dab57372c2",
  },
  sqlite_gz: {
    file: "birds.sqlite.gz",
    size_bytes: 20766019,
    sha256: "42204da125ef193a72d23459b37bae62d98538089662b1b69876a97c70d4579e",
  },
  github_assets: {
    sqlite_gz: 761709197,
    manifest: 761709404,
  },
  counts: {
    species: 11011,
    names: 310074,
    traits: 10423,
    conservation: 10158,
    stickers: 11011,
    subspecies: 19835,
    notes_zh: 1596,
    calls: 29132,
    sources: 8,
  },
} as const;
