// Datapack descriptor served by GET /v1/manifest.
// Synced by hand from data/pack/manifest.json (datapack v1.1.0, built 2026-11-17).
// When a new datapack ships: bump version, update hashes/sizes and the
// GitHub Release asset ids below (the repo is private, so the Worker
// proxies downloads from the Release with its GH_TOKEN secret; see
// GET /v1/pack/<file> in index.ts).
export const DATAPACK = {
  pack: "birds-datapack",
  version: "1.1.0",
  built: "2026-11-17",
  taxonomy: "AviList v2026",
  sqlite: {
    file: "birds.sqlite",
    size_bytes: 58249216,
    sha256: "86a9032548c3281dc96e33bc2695eea2a4d7fb53532e06fdf379b67a5914edad",
  },
  sqlite_gz: {
    file: "birds.sqlite.gz",
    size_bytes: 19219846,
    sha256: "f0518893acdcc316457f7064002888cc2c374c4431379d1c4f856d8d521084e5",
  },
  github_assets: {
    sqlite_gz: 758287091,
    manifest: 758287393,
  },
  counts: {
    species: 11011,
    names: 310074,
    traits: 10423,
    conservation: 10158,
    stickers: 11011,
    subspecies: 19835,
    notes_zh: 1596,
    calls: 64,
    sources: 8,
  },
} as const;
