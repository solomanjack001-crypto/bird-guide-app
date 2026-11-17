// Datapack descriptor served by GET /v1/manifest.
// Synced by hand from data/pack/manifest.json (datapack v1.0.0, built 2026-11-17).
// When a new datapack ships: bump version, update hashes/sizes, and set
// PACK_BASE_URL in wrangler.toml to the new download location.
export const DATAPACK = {
  pack: "birds-datapack",
  version: "1.0.0",
  built: "2026-11-17",
  taxonomy: "AviList v2026",
  sqlite: {
    file: "birds.sqlite",
    size_bytes: 58249216,
    sha256: "b7998029f4633a8cfeb18a2b1608b0d9152e26451f975a10bc9aa9db7c6dbbcc",
  },
  sqlite_gz: {
    file: "birds.sqlite.gz",
    size_bytes: 19187484,
    sha256: "f5582577ade825e7347b9299ddd800238c0c2bfe2c87406b88cdeb6bb4f08cce",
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
