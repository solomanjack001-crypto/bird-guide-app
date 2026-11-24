import org.gradle.api.tasks.Exec

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("org.jetbrains.kotlin.plugin.compose")
}

// The bundled datapack seed (src/main/assets/birds.sqlite.gz, ~22 MB)
// is gitignored and fetched from our own server on the first build via
// the repo script. The app falls back to the classic first-launch
// download when the seed is absent, so this never blocks a build
// offline — it just skips staging.
val fetchBundledPack by tasks.registering(Exec::class) {
    onlyIf { !file("src/main/assets/birds.sqlite.gz").exists() }
    workingDir = rootProject.projectDir.parentFile
    commandLine("bash", "scripts/fetch-bundled-pack.sh", "android")
    isIgnoreExitValue = true
}
tasks.named("preBuild") { dependsOn(fetchBundledPack) }

android {
    namespace = "com.solomanjack.birds"
    // Temporary: AGP 8.8 generation caps at SDK 36 (Android 16); back to
    // 37 (Android 17) together with the AGP 9 upgrade. See root build file.
    compileSdk = 36

    defaultConfig {
        applicationId = "com.solomanjack.birds"
        minSdk = 29          // Android 10+
        targetSdk = 36
        versionCode = 1
        versionName = "0.1.0"
    }

    buildTypes {
        release {
            isMinifyEnabled = false
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions {
        jvmTarget = "17"
    }
    buildFeatures {
        compose = true
        // AGP 8.8 does not generate BuildConfig by default; the
        // Profile screen's DEBUG-only unlock toggle reads
        // BuildConfig.DEBUG.
        buildConfig = true
    }
    packaging {
        resources {
            excludes += "/META-INF/{AL2.0,LGPL2.1}"
        }
    }
}

dependencies {
    // The whole dependency set is pinned to the Kotlin 2.0 / AGP 8.8
    // generation so his Studio's Kotlin plugin can read every jar's
    // metadata. Raise everything together with the AGP 9 upgrade.
    val composeBom = platform("androidx.compose:compose-bom:2024.12.01")
    implementation(composeBom)
    implementation("androidx.core:core-ktx:1.15.0")
    implementation("androidx.activity:activity-compose:1.10.1")
    implementation("androidx.compose.ui:ui")
    implementation("androidx.compose.ui:ui-graphics")
    implementation("androidx.compose.ui:ui-tooling-preview")
    implementation("androidx.compose.material3:material3")
    implementation("androidx.compose.material:material-icons-extended")
    implementation("androidx.navigation:navigation-compose:2.8.5")
    implementation("androidx.lifecycle:lifecycle-viewmodel-compose:2.8.7")
    implementation("androidx.lifecycle:lifecycle-runtime-compose:2.8.7")

    // Audio: Media3 ExoPlayer (streaming from our own server mirrors)
    implementation("androidx.media3:media3-exoplayer:1.5.1")

    // Payments: Play Billing for the one-time full-version buyout
    // (paywall phase 1, 2026-11-22; product "alcedo_full")
    implementation("com.android.billingclient:billing:7.1.1")

    // Images: Glide (memory + disk cache, downsampling)
    implementation("com.github.bumptech.glide:glide:4.16.0")

    // HTTP for manifest / API / call lists
    implementation("com.squareup.okhttp3:okhttp:4.12.0")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.8.1")

    debugImplementation("androidx.compose.ui:ui-tooling")
}
