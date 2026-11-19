// Datapack descriptor served by GET /v1/manifest.
// Synced by hand from data/pack/manifest.json (datapack v1.3.1, built 2026-11-18).
// When a new datapack ships: bump version, update hashes/sizes and the
// GitHub Release asset ids below (the repo is private, so the Worker
// proxies downloads from the Release with its GH_TOKEN secret; see
// GET /v1/pack/<file> in index.ts).
export const DATAPACK = {
  pack: "birds-datapack",
  version: "1.4.0",
  built: "2026-11-19",
  taxonomy: "AviList v2026",
  sqlite: {
    file: "birds.sqlite",
    size_bytes: 73580544,
    sha256: "f1d7b5584eb8423c679adf042a07d8474686cf721ab1b4b71c032663aaa2652d",
  },
  sqlite_gz: {
    file: "birds.sqlite.gz",
    size_bytes: 21847941,
    sha256: "8c4d4f5c97b9ab49dea68ba1e65464f28f3835c423e6a083c38b03c6fba22e55",
  },
  github_assets: {
    sqlite_gz: 765594295,
    manifest: 765594543,
  },
  counts: {
    species: 11011,
    names: 310074,
    traits: 10423,
    conservation: 10158,
    stickers: 11011,
    subspecies: 19835,
    notes_zh: 1596,
    calls: 34808,
    sources: 8,
  },
} as const;
