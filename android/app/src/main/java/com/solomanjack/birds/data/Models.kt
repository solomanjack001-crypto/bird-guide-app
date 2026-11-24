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
    /** Our OWN redrawn sticker's URL — non-null only for species in
     *  the OwnStickers manifest （泉 2026-11-23: huashu sticker files
     *  are never referenced anymore). */
    val stickerUrl: String?,
    /** First real photo from the pack photos table: the display
     *  fallback for species without a sticker of our own. */
    val firstPhotoUrl: String? = null,
    /** Name in the UI language from the pack names table, if any. */
    val nameLocal: String? = null,
) {
    /** Full-size display image, via the fallback chain: our own
     *  sticker, else the first photo, else null — null is what makes
     *  the UI show the mist silhouette placeholder. */
    val displayImageUrl: String? get() = stickerUrl ?: firstPhotoUrl

    /** Thumbnail variant of the display image for lists and grids:
     *  the own sticker's thumb, else the photo itself (Glide
     *  downsamples it into the cell). */
    val displayThumbUrl: String?
        get() = stickerUrl?.let { OwnStickers.thumbUrl(it) } ?: firstPhotoUrl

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
    /** CITES appendix ("I"/"II"/"III") from the conservation table;
     *  only ~178 species carry one (P1 保护现状 row). */
    val cites: String? = null,
    /** Genus from the species row; backs the 相似物种 query. */
    val genus: String? = null,
    /** External database ids (species table), backing the 外部资料
     *  link rows; null when the species has no entry there (P1). */
    val wikipediaZh: String? = null,
    val ebirdCode: String? = null,
    val avibaseId: String? = null,
    val gbifId: String? = null,
    val wikidataId: String? = null,
    val hasNotesZh: Boolean,
    val trophicLevel: String?,
    val trophicNiche: String?,
    val primaryLifestyle: String?,
    val rangeBreedingRegion: String?,
    val beakCulmenMm: Double?,
    val beakWidthMm: Double?,
    val beakDepthMm: Double?,
    val handWingIndex: Double?,
    val tailMm: Double?,
    val tarsusMm: Double?,
    val habitatDensity: Int?,
    val subspecies: List<SubspeciesEntry> = emptyList(),
) {
    val rangeDisplay: String?
        get() = if (AppLanguage.isChinese) (rangeZh ?: rangeText) else (rangeText ?: rangeZh)

    // MARK: Eco profile （生态名片， mirrors iOS SpeciesDetail eco helpers)

    /** Realm codes from the pack's range_breeding_region ("PAL, OR"). */
    val realmCodes: List<String>
        get() = rangeBreedingRegion?.split(",")?.map { it.trim() }?.filter { it.isNotEmpty() }
            ?: emptyList()

    val realmText: String?
        get() = realmCodes.takeIf { it.isNotEmpty() }
            ?.joinToString(if (AppLanguage.isChinese) "、" else ", ") { ecoRealmLabel(it) }

    val dietText: String?
        get() {
            val niche = ecoDietLabel(trophicNiche)
            if (trophicNiche == "Omnivore") return niche
            return listOfNotNull(ecoLevelLabel(trophicLevel), niche)
                .takeIf { it.isNotEmpty() }?.joinToString(" · ")
        }

    val lifestyleText: String?
        get() = ecoLifestyleLabel(primaryLifestyle)

    /** Habitat row: habitat + density qualifier ("森林 · 郁闭"). */
    val habitatText: String?
        get() {
            val hab = if (AppLanguage.isChinese) ecoHabitatLabelZh(habitat) else habitat
            val den = when (habitatDensity) {
                1 -> if (AppLanguage.isChinese) "开阔" else "Open"
                2 -> if (AppLanguage.isChinese) "半开阔" else "Semi-open"
                3 -> if (AppLanguage.isChinese) "郁闭" else "Dense"
                else -> null
            }
            return listOfNotNull(hab, den).takeIf { it.isNotEmpty() }?.joinToString(" · ")
        }

    /** Spread note （分布特点）: widespread / restricted to one named
     *  place, derived conservatively from the range text (as iOS). */
    val spreadNote: String?
        get() {
            val zh = AppLanguage.isChinese
            if (zh && !rangeZh.isNullOrBlank()) {
                val rz = rangeZh
                val colon = rz.indexOf('：')
                if (colon >= 0) {
                    val spec = rz.substring(colon + 1).trim()
                    if (spec.contains("广泛分布") || realmCodes.size >= 4) return "广布种"
                    val directionalOnly = Regex("^[东南西北中]+[部区]?$").matches(spec)
                    val hasSeparator = spec.any { it in "、至和，,；;（）()" }
                    if (spec.length <= 12 && spec.isNotEmpty() && !spec.contains("分布")
                        && !hasSeparator && !directionalOnly
                    ) return "仅分布于$spec"
                    return null
                }
            }
            if (!rangeText.isNullOrBlank()) {
                val m = Regex("endemic to ([^;,.(]+)", RegexOption.IGNORE_CASE)
                    .find(rangeText)
                val place = m?.groupValues?.get(1)?.trim()
                if (!place.isNullOrEmpty()) {
                    return if (zh) "仅分布于$place" else "Only found in $place"
                }
            }
            if (realmCodes.size >= 4) return if (zh) "广布种" else "Widespread"
            return null
        }

    /** One-sentence templated intro (zh / en only, as iOS). */
    val ecoIntro: String?
        get() {
            if (AppLanguage.isChinese) {
                val clauses = mutableListOf<String>()
                ecoHabitatLabelZh(habitat)?.let { clauses += "主要栖息于$it" }
                when (trophicNiche) {
                    "Omnivore" -> clauses += "食性广泛"
                    else -> ecoFoodZh(trophicNiche)?.let { clauses += "以${it}为食" }
                }
                when (primaryLifestyle) {
                    "Insessorial" -> clauses += "多在枝头活动"
                    "Terrestrial" -> clauses += "多在地面活动"
                    "Aerial" -> clauses += "多在空中活动"
                    "Aquatic" -> clauses += "多在水域活动"
                }
                when (migration) {
                    "sedentary" -> clauses += "为留鸟"
                    "migratory" -> clauses += "为迁徙性候鸟"
                    "partially migratory" -> clauses += "部分种群会迁徙"
                }
                return if (clauses.size >= 2) clauses.joinToString("，") + "。" else null
            }
            if (java.util.Locale.getDefault().language == "en") {
                val clauses = mutableListOf<String>()
                ecoHabitatPhraseEn(habitat)?.let { clauses += "Mainly inhabits $it" }
                when (trophicNiche) {
                    "Omnivore" -> clauses += "feeds on a wide variety of food"
                    else -> ecoFoodEn(trophicNiche)?.let { clauses += "feeds on $it" }
                }
                when (primaryLifestyle) {
                    "Insessorial" -> clauses += "mostly active among branches"
                    "Terrestrial" -> clauses += "mostly active on the ground"
                    "Aerial" -> clauses += "mostly active in the air"
                    "Aquatic" -> clauses += "mostly active on water"
                }
                when (migration) {
                    "sedentary" -> clauses += "a resident species"
                    "migratory" -> clauses += "a migratory species"
                    "partially migratory" -> clauses += "partially migratory"
                }
                return if (clauses.size >= 2) clauses.joinToString("; ") + "." else null
            }
            return null
        }
}

/** One subspecies row (AviList): trinomial name, authority, range prose. */
data class SubspeciesEntry(
    val name: String,
    val authority: String?,
    val rangeText: String?,
)

// Eco vocab labels (zh / en), mirroring the iOS string-catalog values.
private fun ecoDietLabel(raw: String?): String? {
    if (raw.isNullOrBlank()) return null
    if (!AppLanguage.isChinese) return when (raw) {
        "Invertivore" -> "Mainly invertebrates"
        "Omnivore" -> "Omnivore"
        "Frugivore" -> "Mainly fruit"
        "Aquatic predator" -> "Aquatic prey"
        "Granivore" -> "Mainly seeds"
        "Nectarivore" -> "Mainly nectar"
        "Vertivore" -> "Vertebrate prey"
        "Herbivore terrestrial" -> "Terrestrial plants"
        "Herbivore aquatic" -> "Aquatic plants"
        "Scavenger" -> "Carrion"
        else -> raw
    }
    return when (raw) {
        "Invertivore" -> "主食无脊椎动物"
        "Omnivore" -> "杂食"
        "Frugivore" -> "主食果实"
        "Aquatic predator" -> "捕食水生动物"
        "Granivore" -> "主食种子"
        "Nectarivore" -> "主食花蜜"
        "Vertivore" -> "捕食脊椎动物"
        "Herbivore terrestrial" -> "陆生植食"
        "Herbivore aquatic" -> "水生植食"
        "Scavenger" -> "食腐"
        else -> raw
    }
}

private fun ecoLevelLabel(raw: String?): String? {
    if (raw.isNullOrBlank()) return null
    if (!AppLanguage.isChinese) return raw
    return when (raw) {
        "Carnivore" -> "食肉"
        "Herbivore" -> "植食"
        "Omnivore" -> "杂食"
        "Scavenger" -> "食腐"
        else -> raw
    }
}

private fun ecoLifestyleLabel(raw: String?): String? {
    if (raw.isNullOrBlank()) return null
    if (!AppLanguage.isChinese) return when (raw) {
        "Insessorial" -> "Perching"
        "Terrestrial" -> "Ground-dwelling"
        "Generalist" -> "Generalist"
        "Aerial" -> "Aerial"
        "Aquatic" -> "Aquatic"
        else -> raw
    }
    return when (raw) {
        "Insessorial" -> "栖枝"
        "Terrestrial" -> "地栖"
        "Generalist" -> "多样"
        "Aerial" -> "空栖"
        "Aquatic" -> "水栖"
        else -> raw
    }
}

private fun ecoRealmLabel(code: String): String {
    if (!AppLanguage.isChinese) return when (code) {
        "PAL" -> "Palearctic"
        "OR" -> "Oriental"
        "AF" -> "Africa"
        "NA" -> "North America"
        "MA" -> "Middle America"
        "SA" -> "South America"
        "AU" -> "Australasia"
        "PO" -> "Pacific islands"
        else -> code
    }
    return when (code) {
        "PAL" -> "古北界"
        "OR" -> "东洋界"
        "AF" -> "非洲"
        "NA" -> "北美洲"
        "MA" -> "中美洲"
        "SA" -> "南美洲"
        "AU" -> "澳大拉西亚"
        "PO" -> "太平洋岛屿"
        else -> code
    }
}

private fun ecoHabitatLabelZh(raw: String?): String? = when (raw) {
    "Forest" -> "森林"
    "Woodland" -> "疏林"
    "Shrubland" -> "灌丛"
    "Grassland" -> "草原"
    "Wetland" -> "湿地"
    "Riverine" -> "河流溪畔"
    "Coastal" -> "海岸"
    "Marine" -> "海洋"
    "Rock" -> "岩壁山地"
    "Desert" -> "荒漠"
    "Human Modified" -> "城乡农田"
    else -> null
}

private fun ecoFoodZh(raw: String?): String? = when (raw) {
    "Invertivore" -> "昆虫等无脊椎动物"
    "Frugivore" -> "果实"
    "Granivore" -> "种子和谷物"
    "Nectarivore" -> "花蜜"
    "Aquatic predator" -> "鱼虾等水生动物"
    "Vertivore" -> "小型脊椎动物"
    "Herbivore terrestrial" -> "植物茎叶"
    "Herbivore aquatic" -> "水生植物"
    "Scavenger" -> "动物残体"
    else -> null
}

private fun ecoHabitatPhraseEn(raw: String?): String? = when (raw) {
    "Forest" -> "forests"
    "Woodland" -> "woodlands"
    "Shrubland" -> "shrubland"
    "Grassland" -> "grasslands"
    "Wetland" -> "wetlands"
    "Riverine" -> "riverbanks"
    "Coastal" -> "coasts"
    "Marine" -> "open seas"
    "Rock" -> "rocky terrain"
    "Desert" -> "deserts"
    "Human Modified" -> "farmland and settlements"
    else -> null
}

private fun ecoFoodEn(raw: String?): String? = when (raw) {
    "Invertivore" -> "insects and other invertebrates"
    "Frugivore" -> "fruit"
    "Granivore" -> "seeds and grain"
    "Nectarivore" -> "nectar"
    "Aquatic predator" -> "fish and other aquatic animals"
    "Vertivore" -> "small vertebrates"
    "Herbivore terrestrial" -> "leaves and stems"
    "Herbivore aquatic" -> "aquatic plants"
    "Scavenger" -> "carrion"
    else -> null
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
    /** Recording date from the pack calls table ("yyyy-MM-dd"), shown
     *  with the country on the row's place/date sub-line (P1). */
    val recordedDate: String? = null,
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
            // NOTE: since 泉 2026-11-21 the app displays NO
            // sonogram images anywhere — every recording strip and
            // the player panel draw the native waveform bars
            // (SonoBars) instead. This stays as data plumbing.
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
