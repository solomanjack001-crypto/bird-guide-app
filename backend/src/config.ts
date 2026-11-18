// Datapack descriptor served by GET /v1/manifest.
// Synced by hand from data/pack/manifest.json (datapack v1.3.0, built 2026-11-18).
// When a new datapack ships: bump version, update hashes/sizes and the
// GitHub Release asset ids below (the repo is private, so the Worker
// proxies downloads from the Release with its GH_TOKEN secret; see
// GET /v1/pack/<file> in index.ts).
export const DATAPACK = {
  pack: "birds-datapack",
  version: "1.3.0",
  built: "2026-11-18",
  taxonomy: "AviList v2026",
  sqlite: {
    file: "birds.sqlite",
    size_bytes: 72081408,
    sha256: "68dd902586f639769380f752f2d0e1fdcdc4e487c0fbe897963759d32312a4c5",
  },
  sqlite_gz: {
    file: "birds.sqlite.gz",
    size_bytes: 21767367,
    sha256: "e12e697f22ee4d0782c9e185adfd0ff5935e9417dc571e05a78c74c77cf3dadb",
  },
  github_assets: {
    sqlite_gz: 762162726,
    manifest: 762162861,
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
