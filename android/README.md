# Birds for Android

The Android counterpart of the iOS app, built from the same blueprint:
same datapack (downloaded from tangoai.club, fully offline afterwards),
same self-hosted backend, same 晨雾青谷 design, same rules — playback
state lives on the recording row (no bottom mini player), playback
prefers our own server's mirrors.

- **Stack**: Kotlin + Jetpack Compose (Material 3), Media3 ExoPlayer,
  Coil 3, OkHttp. Raw SQLite reads over the downloaded pack, like iOS.
- **Targets**: the product target is Android 17 (API 37). The project
  TEMPORARILY builds on the AGP 8.8 generation (compile/target SDK 36)
  because the current Android Studio install supports at most AGP 8.8
  （泉 2026-11-20: 先跑起来，以后再升）. Min SDK 29 (Android 10).
- **Package**: `com.solomanjack.birds` (same id as iOS).

## Open & run

1. Android Studio → Open → select this `android/` folder.
2. Let Gradle sync (AGP 8.8.0, Gradle 8.11.1, Kotlin 2.1.0,
   Compose BOM 2025.11.00; repositories include Aliyun mirrors first —
   direct access to dl.google.com is flaky from China).
3. Run on a device/emulator (API 29+). The datapack ships bundled in
   the app (assets/birds.sqlite.gz, staged automatically on first build
   by scripts/fetch-bundled-pack.sh): first launch inflates it locally
   and verifies its SHA-256 — no download wait. Newer packs are fetched
   in the background afterwards and swap in on the next launch. If the
   seed is absent, the app falls back to the classic first-launch
   download from tangoai.club.

## Upgrade path back to Android 17

When Android Studio is upgraded to a version that supports AGP 9:
AGP 9.0.0 + Gradle 9.1.0 + Kotlin 2.2.21, remove the
`org.jetbrains.kotlin.android` plugin and the `kotlinOptions` block
(AGP 9 has built-in Kotlin), raise compile/target SDK to 37, and drop
`android.suppressUnsupportedCompileSdk` from gradle.properties.

## Milestones

- **M1 (this drop)**: project scaffold, 晨雾青谷 theme, datapack
  download/install layer, 4-tab shell, Discover (daily bird + popular),
  Guide (orders → families → species + search), species detail
  (sticker hero, AVONET grid, range, pack picks + full call list) with
  in-row ExoPlayer playback. Quiz / Profile are placeholders.
  Strings ship in zh (source) + en; species names already resolve from
  the pack's 46-language names table with the iOS fallback chain.
- **M2**: quiz, favorites + profile stats, onboarding, full player screen.
- **M3**: 27-language UI generation from the iOS translation data,
  per-app language, lock-screen playback (MediaSession), image cache tuning.
- With datapack **v1.5**: photo gallery (photos first, sticker last),
  top-pick mirroring + origin-cache playback URLs (see PlayUrls).
