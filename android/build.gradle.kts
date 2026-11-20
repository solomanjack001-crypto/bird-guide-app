// Top-level build file.
// TEMPORARY DOWNGRADE (泉 2026-11-20): his Android Studio supports at most
// AGP 8.8, so the project runs on the AGP 8.8 generation for now. When
// Studio is upgraded, return to AGP 9.0.0 + Gradle 9.1.0 + Kotlin 2.2.21,
// drop the kotlin.android plugin again (AGP 9 has built-in Kotlin), and
// raise compile/target SDK back to 37 (Android 17).
plugins {
    id("com.android.application") version "8.8.0" apply false
    // Kotlin 2.0.21: the newest metadata format his Studio's Kotlin plugin
    // can read (2.1+ shows up as "unsupported binary format" in the IDE).
    id("org.jetbrains.kotlin.android") version "2.0.21" apply false
    id("org.jetbrains.kotlin.plugin.compose") version "2.0.21" apply false
}
