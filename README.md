# Alcedo · 翠语 — Bird Sound ID & Field Guide

A world bird field guide covering **all 11,011 species** (AviList taxonomy),
built as dual native apps — **SwiftUI on iOS** and **Kotlin / Jetpack Compose
on Android** — sharing one offline-first SQLite datapack.

## What's inside

- **11,011 species** with taxonomy, distribution, measurements (AVONET),
  conservation status (IUCN / CITES), and names in **46 languages**
- **35,000+ curated bird-call recordings** with per-recording license tracking,
  plus a full catalogue of 211,000+ recordings
- **52,000+ photos** across 10,735 species, each with photographer credit
- **10,822 self-produced species illustrations** — AI-redrawn from reference
  photos under a documentary-realism standard, every one passing an
  independent audit pipeline (anatomy, plumage, orientation, leg proportions)
- **Call quiz** (听声辨鸟), personal **life list**, favorites
- **UI in 27 languages**; species names follow the UI language with fallback
  to English and Latin
- Offline-first: the datapack ships bundled with the app and hot-updates in
  the background; media streams from self-hosted storage, no runtime
  dependency on third-party APIs

## Architecture

```
bird-guide-app/
├── Birds/          # iOS app (SwiftUI, AVPlayer-based audio engine)
├── android/        # Android app (Kotlin, Compose, Media3 ExoPlayer)
├── backend/        # birds-api: Python-stdlib API server
├── data/           # datapack manifests and license records
├── data-pipeline/  # datapack build pipeline
├── scripts/        # localization and asset tooling
└── docs/           # product, i18n and release documentation
```

## Data sources & licensing

All data comes from open sources with per-item license tracking in the
datapack: AviList / IOC taxonomy, AVONET traits, xeno-canto and iNaturalist
recordings, Wikimedia Commons and iNaturalist photos. Each photo and
recording keeps its author, license and source page in the database.
Chinese field-guide notes are CC BY-SA 4.0.

## Status

Actively maintained by a single developer. Preparing for App Store /
Google Play release; the apps will be free with a one-time unlock for the
full catalogue.

## License

The source code in this repository is licensed under the [GNU General Public License v3.0](LICENSE). Data, photos and recordings remain under their original licenses as recorded per item in the datapack.
