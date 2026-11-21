package com.solomanjack.birds.data

import java.util.Locale

/**
 * Language handling mirroring iOS AppLanguage.swift:
 * - UI strings come from Android resources (system language).
 * - Species names resolve from the datapack `names` table by UI language,
 *   with the fallback chain: UI language -> English -> Latin name.
 */
object AppLanguage {
    private val uiLocale: Locale get() = Locale.getDefault()

    val isChinese: Boolean get() = uiLocale.language == "zh"

    /** Language code used to query the pack `names` table. */
    val packNameLang: String
        get() = when (uiLocale.language) {
            "zh" -> "zh-Hans"   // read from species columns directly
            "en" -> "en"        // read from species columns directly
            "pt" -> "pt-x-lusophone"
            "nb", "nn", "no" -> "no"
            else -> uiLocale.language
        }

    /** True when the names table must be consulted for species names. */
    val usesNamesTable: Boolean get() = packNameLang != "zh-Hans" && packNameLang != "en"
}

data class SpeciesSummary(
    val id: String,
    val nameZh: String?,
    val nameEn: String?,
    val scientificName: String,
    val orderEn: String,
    val orderZh: String?,
    val familyEn: String,
    val familyZh: String?,
    val xcCount: Int,
    /** Number of picks carried in the datapack for this species. */
    val callCount: Int = 0,
    val iucn: String? = null,
    val stickerUrl: String?,
    /** Name in the UI language from the pack names table, if any. */
    val nameLocal: String? = null,
) {
    /** iOS displayCallCount: what the app can actually list — the
     *  full list is capped at 30 per species （泉 2026-11-21), so the
     *  raw XC archive total (thousands) is never displayed. */
    val displayCallCount: Int get() = if (xcCount > 0) minOf(xcCount, 30) else callCount

    val hasCalls: Boolean get() = callCount > 0
    /** Display name with the same fallback rules as iOS. */
    val displayName: String
        get() = when {
            AppLanguage.isChinese -> nameZh ?: nameEn ?: scientificName
            AppLanguage.usesNamesTable -> nameLocal ?: nameEn ?: scientificName
            else -> nameEn ?: scientificName
        }

    val familyDisplay: String
        get() = if (AppLanguage.isChinese) (familyZh ?: familyEn) else familyEn

    val orderDisplay: String
        get() = if (AppLanguage.isChinese) (orderZh ?: orderEn) else orderEn
}

data class SpeciesDetail(
    val summary: SpeciesSummary,
    val rangeZh: String?,
    val rangeText: String?,
    val massG: Double?,
    val wingMm: Double?,
    val habitat: String?,
    val migration: String?,
    val iucn: String?,
    val chinaProtection: String?,
    val hasNotesZh: Boolean,
) {
    val rangeDisplay: String?
        get() = if (AppLanguage.isChinese) (rangeZh ?: rangeText) else (rangeText ?: rangeZh)
}

data class BirdCall(
    val id: String,
    val speciesId: String,
    val source: String,
    val recordist: String?,
    val license: String?,
    val quality: String?,
    val callType: String?,
    val lengthSec: Double?,
    val country: String?,
    val fileUrl: String?,
    val mirrorUrl: String?,
    val sonoUrl: String?,
    val pageUrl: String?,
    val isFeatured: Boolean = false,
) {
    /**
     * The single place playback URLs are resolved (mirrors iOS
     * BirdCall.playURL). Playback prefers our own server mirror. When the
     * v1.5 origin-cache ships on tangoai.club, non-mirrored rows will
     * resolve to our server here too — 泉 2026-11-20: playback always goes
     * through our own server, never a third-party stream.
     */
    val playUrl: String? get() = PlayUrls.resolve(mirrorUrl, fileUrl, pageUrl)

    val isMirrored: Boolean get() = !mirrorUrl.isNullOrBlank()

    /** Sonogram to show: our mirror's when mirrored; xeno-canto
     * images route through our pull-through endpoint (泉
     * 2026-11-20: everything via our own server). */
    val displaySonoUrl: String?
        get() {
            val xcId = pageUrl?.trimEnd('/')?.substringAfterLast('/')
            val idOk = !xcId.isNullOrBlank() && xcId.all { it.isDigit() }
            if (isMirrored) {
                return if (idOk) "https://tangoai.club/birds/sono/$xcId.png" else sonoUrl
            }
            // XC-hosted sonograms are deliberately NOT fetched: the
            // pull-through just 302s to xeno-canto (our server is
            // walled) and stalls the list （泉 2026-11-21). Null here
            // makes the UI draw the unified native waveform bars
            // (SonoBars, W10 palette) instead.
            val sono = sonoUrl
            return if (sono != null && !sono.contains("xeno-canto.org")) sono else null
        }
}

object PlayUrls {
    /**
     * Mirror first; otherwise our pull-through cache endpoint
     * (泉 2026-11-20: playback always goes through our own server —
     * the endpoint 302s to the cached file once it has it, and only
     * falls back to the source while xeno-canto's bot wall blocks
     * server-side fetches); non-XC rows keep their file URL.
     */
    fun resolve(mirrorUrl: String?, fileUrl: String?, pageUrl: String?): String? {
        mirrorUrl?.takeIf { it.isNotBlank() }?.let { return it }
        val xcId = pageUrl?.trimEnd('/')?.substringAfterLast('/')
        if (!xcId.isNullOrBlank() && xcId.all { it.isDigit() }) {
            return "https://tangoai.club/v1/xc/$xcId.mp3"
        }
        return fileUrl?.takeIf { it.isNotBlank() }
    }
}

/** Quiz payload from GET /v1/quiz (same shape as iOS BirdsAPI.Quiz). */
data class QuizOption(val speciesId: String, val nameZh: String?, val nameEn: String)

data class QuizQuestion(
    val audioUrl: String,
    val callType: String?,
    val license: String?,
    val recordist: String?,
    val options: List<QuizOption>,
    val answerSpeciesId: String,
)

data class Quiz(val count: Int, val questions: List<QuizQuestion>)

/** One real photo from the pack's photos table (v1.5+). */
data class BirdPhoto(
    val id: String,
    val url: String,
    val author: String?,
    val license: String?,
    val source: String?,
) {
    /** Credit parts after the localized "照片" prefix (as iOS). */
    val creditParts: String
        get() = listOfNotNull(
            author?.takeIf { it.isNotBlank() }?.let { "\u00A9 $it" },
            source?.takeIf { it.isNotBlank() },
            license?.takeIf { it.isNotBlank() },
        ).joinToString(" \u00B7 ")
}

/** Chinese field-ID notes (shown only in Chinese UI, as on iOS). */
data class NotesZh(
    val impression: String?,
    val marks: List<String>,
    val sexAge: String?,
    val funFact: String?,
)

data class OrderInfo(val en: String, val zh: String?, val speciesCount: Int) {
    val display: String get() = if (AppLanguage.isChinese) (zh ?: en) else en
}

data class FamilyInfo(val en: String, val zh: String?, val english: String?, val speciesCount: Int) {
    val display: String get() = if (AppLanguage.isChinese) (zh ?: en) else en
}
