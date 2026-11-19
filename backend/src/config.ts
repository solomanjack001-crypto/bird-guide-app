// Datapack descriptor served by GET /v1/manifest.
// Synced by hand from data/pack/manifest.json (datapack v1.4.1, built 2026-11-19).
// NOTE (2026-11-19): primary pack distribution moved to our own server
// (tangoai.club/birds/pack/, static manifest + gz); current Apps fetch
// the manifest there. This Worker descriptor + the /v1/pack proxy are
// the legacy path for older App builds, kept in sync per release.
export const DATAPACK = {
  pack: "birds-datapack",
  version: "1.4.1",
  built: "2026-11-19",
  taxonomy: "AviList v2026",
  sqlite: {
    file: "birds.sqlite",
    size_bytes: 73580544,
    sha256: "b3a9fa0eb7eae486e40830ec669c46b9f3fe3b61b846dcad5ef45fbaf17a718a",
  },
  sqlite_gz: {
    file: "birds.sqlite.gz",
    size_bytes: 21832012,
    sha256: "1c8a3fb092ee8d0007a4b3734b9984124aa56938f0e93818a585a7a91b79381e",
  },
  github_assets: {
    sqlite_gz: 766516063,
    manifest: 766517121,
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
