// Top-level build file. Versions are pinned for Android 17 (API 37);
// if Android Studio offers an AGP/Gradle upgrade on first open, take it —
// the app code does not depend on exact tool versions.
plugins {
    id("com.android.application") version "9.0.0" apply false
    // No org.jetbrains.kotlin.android declaration: AGP 9 carries built-in
    // Kotlin support and rejects the standalone plugin.
    id("org.jetbrains.kotlin.plugin.compose") version "2.2.21" apply false
}
