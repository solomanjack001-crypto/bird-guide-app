package com.solomanjack.birds.data

import android.database.Cursor
import android.database.sqlite.SQLiteDatabase

/**
 * Read layer over the datapack SQLite — the same queries as iOS
 * BirdDatabase.swift (orders -> families -> species, quality-first call
 * picks, localized names from the `names` table).
 * All calls are blocking; invoke from a background dispatcher.
 */
class BirdRepository(
    private val db: SQLiteDatabase,
    private val ownStickers: OwnStickers,
) {

    private val localizedNames: Map<String, String> by lazy {
        if (!AppLanguage.usesNamesTable) return@lazy emptyMap()
        val map = HashMap<String, String>(11011)
        db.rawQuery(
            "SELECT species_id, name FROM names WHERE lang = ?",
            arrayOf(AppLanguage.packNameLang)
        ).use { c ->
            while (c.moveToNext()) map[c.getString(0)] = c.getString(1)
        }
        map
    }

    private fun Cursor.str(col: String): String? {
        val i = getColumnIndex(col)
        return if (i < 0 || isNull(i)) null else getString(i)
    }

    private fun Cursor.dbl(col: String): Double? {
        val i = getColumnIndex(col)
        return if (i < 0 || isNull(i)) null else getDouble(i)
    }

    private fun summary(c: Cursor): SpeciesSummary {
        val id = c.getString(c.getColumnIndexOrThrow("id"))
        val orderEn = c.str("order_en") ?: ""
        val familyEn = c.str("family_en") ?: ""
        return SpeciesSummary(
            id = id,
            nameZh = c.str("name_zh"),
            nameEn = c.str("name_en"),
            scientificName = c.str("scientific_name") ?: id.replace('_', ' '),
            orderEn = orderEn,
            orderZh = c.str("order_zh"),
            familyEn = familyEn,
            familyZh = c.str("family_zh"),
            xcCount = c.dbl("xc_count")?.toInt() ?: 0,
            callCount = c.dbl("call_count")?.toInt() ?: 0,
            iucn = c.str("iucn"),
            // Sticker URL only for species we redrew ourselves
            // (OwnStickers manifest); the pack's stickers table and
            // the huashu file tree behind it are no longer consulted
            // （泉 2026-11-23).
            stickerUrl = if (ownStickers.has(id)) {
                OwnStickers.fullUrl(orderEn, familyEn, id)
            } else null,
            firstPhotoUrl = firstPhotoBySpecies[id],
            nameLocal = localizedNames[id],
        )
    }

    private val summarySql = """
        SELECT s.id, s.name_zh, s.name_en, s.scientific_name, s.order_en, s.order_zh,
               s.family_en, s.family_zh, s.xc_count,
               (SELECT COUNT(*) FROM calls cl WHERE cl.species_id = s.id) AS call_count,
               cv.iucn AS iucn
        FROM species s
        LEFT JOIN conservation cv ON cv.species_id = s.id
    """.trimIndent()

    fun orders(): List<OrderInfo> {
        val out = ArrayList<OrderInfo>()
        db.rawQuery(
            "SELECT order_en, order_zh, COUNT(*) AS n FROM species GROUP BY order_en ORDER BY MIN(seq)",
            null
        ).use { c -> while (c.moveToNext()) out += OrderInfo(c.getString(0), c.getString(1), c.getInt(2)) }
        return out
    }

    fun families(orderEn: String): List<FamilyInfo> {
        val out = ArrayList<FamilyInfo>()
        db.rawQuery(
            "SELECT family_en, family_zh, family_english, COUNT(*) AS n FROM species WHERE order_en = ? GROUP BY family_en ORDER BY MIN(seq)",
            arrayOf(orderEn)
        ).use { c -> while (c.moveToNext()) out += FamilyInfo(c.getString(0), c.getString(1), c.getString(2), c.getInt(3)) }
        return out
    }

    fun speciesByFamily(familyEn: String, limit: Int = 300): List<SpeciesSummary> {
        val out = ArrayList<SpeciesSummary>()
        db.rawQuery(
            "$summarySql WHERE s.family_en = ? ORDER BY s.seq LIMIT ?",
            arrayOf(familyEn, limit.toString())
        ).use { c -> while (c.moveToNext()) out += summary(c) }
        return out
    }

    fun speciesById(id: String): SpeciesSummary? {
        db.rawQuery("$summarySql WHERE s.id = ?", arrayOf(id)).use { c ->
            return if (c.moveToFirst()) summary(c) else null
        }
    }

    /** Species with playable picks, most-recorded first (Discover rail). */
    fun popular(limit: Int = 12): List<SpeciesSummary> {
        val out = ArrayList<SpeciesSummary>()
        db.rawQuery(
            """$summarySql
               WHERE s.xc_count > 0 AND EXISTS (SELECT 1 FROM calls cl WHERE cl.species_id = s.id)
               ORDER BY s.xc_count DESC LIMIT ?""",
            arrayOf(limit.toString())
        ).use { c -> while (c.moveToNext()) out += summary(c) }
        return out
    }

    fun search(query: String, limit: Int = 40): List<SpeciesSummary> {
        val q = "%$query%"
        val out = ArrayList<SpeciesSummary>()
        db.rawQuery(
            """$summarySql
               WHERE s.name_zh LIKE ? OR s.name_en LIKE ? OR s.scientific_name LIKE ?
                  OR s.id IN (SELECT species_id FROM names WHERE name LIKE ?)
               ORDER BY s.xc_count DESC LIMIT ?""",
            arrayOf(q, q, q, q, limit.toString())
        ).use { c -> while (c.moveToNext()) out += summary(c) }
        return out
    }

    fun detail(id: String): SpeciesDetail? {
        val head = speciesById(id) ?: return null
        val base = db.rawQuery(
            """SELECT s.range_zh, s.range_text, s.range_breeding_region,
                      s.genus, s.wikipedia_zh, s.ebird, s.avibase, s.gbif, s.wikidata,
                      t.mass_g, t.wing_mm, t.habitat, t.migration,
                      t.trophic_level, t.trophic_niche, t.primary_lifestyle,
                      t.beak_culmen_mm, t.beak_width_mm, t.beak_depth_mm,
                      t.hand_wing_index, t.tail_mm, t.tarsus_mm, t.habitat_density,
                      c.iucn, c.china_protection, c.cites,
                      EXISTS(SELECT 1 FROM notes_zh n WHERE n.species_id = s.id) AS has_notes
               FROM species s
               LEFT JOIN traits t ON t.species_id = s.id
               LEFT JOIN conservation c ON c.species_id = s.id
               WHERE s.id = ?""",
            arrayOf(id)
        ).use { c ->
            if (!c.moveToFirst()) return@use null
            SpeciesDetail(
                summary = head,
                rangeZh = c.str("range_zh"),
                rangeText = c.str("range_text"),
                massG = c.dbl("mass_g"),
                wingMm = c.dbl("wing_mm"),
                habitat = c.str("habitat"),
                migration = c.str("migration"),
                iucn = c.str("iucn"),
                chinaProtection = c.str("china_protection"),
                cites = c.str("cites"),
                genus = c.str("genus"),
                wikipediaZh = c.str("wikipedia_zh"),
                ebirdCode = c.str("ebird"),
                avibaseId = c.str("avibase"),
                gbifId = c.str("gbif"),
                wikidataId = c.str("wikidata"),
                hasNotesZh = (c.dbl("has_notes") ?: 0.0) > 0.5,
                trophicLevel = c.str("trophic_level"),
                trophicNiche = c.str("trophic_niche"),
                primaryLifestyle = c.str("primary_lifestyle"),
                rangeBreedingRegion = c.str("range_breeding_region"),
                beakCulmenMm = c.dbl("beak_culmen_mm"),
                beakWidthMm = c.dbl("beak_width_mm"),
                beakDepthMm = c.dbl("beak_depth_mm"),
                handWingIndex = c.dbl("hand_wing_index"),
                tailMm = c.dbl("tail_mm"),
                tarsusMm = c.dbl("tarsus_mm"),
                habitatDensity = c.dbl("habitat_density")?.toInt(),
            )
        } ?: return null
        val subs = mutableListOf<SubspeciesEntry>()
        db.rawQuery(
            "SELECT name, authority, range_text FROM subspecies WHERE species_id = ? ORDER BY name",
            arrayOf(id)
        ).use { c ->
            while (c.moveToNext()) {
                val epithet = c.str("name") ?: continue
                subs += SubspeciesEntry(
                    name = "${head.scientificName} $epithet",
                    authority = c.str("authority"),
                    rangeText = c.str("range_text"),
                )
            }
        }
        return base.copy(subspecies = subs)
    }

    private val hasPhotos: Boolean by lazy {
        db.rawQuery(
            "SELECT name FROM sqlite_master WHERE type='table' AND name='photos'",
            null,
        ).use { it.moveToFirst() }
    }

    /** First photo (lowest idx) per species, resolved once — backs
     *  the display-image fallback chain on SpeciesSummary for the
     *  many list surfaces that never load a full photo list. */
    private val firstPhotoBySpecies: Map<String, String> by lazy {
        if (!hasPhotos) return@lazy emptyMap()
        val map = HashMap<String, String>(11000)
        db.rawQuery(
            """SELECT species_id, file FROM photos
               WHERE idx = (SELECT MIN(idx) FROM photos p
                            WHERE p.species_id = photos.species_id)""",
            null,
        ).use { c ->
            while (c.moveToNext()) {
                val sid = c.str("species_id") ?: continue
                val file = c.str("file") ?: continue
                map[sid] = "https://tangoai.club/birds/photos/$sid/$file"
            }
        }
        map
    }

    /** Real photos for the detail gallery (pack v1.5+); empty on
     * older packs, where the gallery falls back to the sticker. */
    fun photos(speciesId: String): List<BirdPhoto> {
        if (!hasPhotos) return emptyList()
        val out = ArrayList<BirdPhoto>()
        db.rawQuery(
            """SELECT idx, file, author, license, source FROM photos
               WHERE species_id = ? ORDER BY idx""",
            arrayOf(speciesId),
        ).use { c ->
            while (c.moveToNext()) {
                val file = c.str("file") ?: continue
                out += BirdPhoto(
                    id = "$speciesId-${c.dbl("idx")?.toInt() ?: out.size}",
                    url = "https://tangoai.club/birds/photos/$speciesId/$file",
                    author = c.str("author"),
                    license = c.str("license"),
                    source = c.str("source"),
                )
            }
        }
        return out
    }

    /** Pack picks in the App's quality-first order (same SQL as iOS). */
    fun calls(speciesId: String, limit: Int = 50): List<BirdCall> {
        val out = ArrayList<BirdCall>()
        db.rawQuery(
            """SELECT * FROM calls WHERE species_id = ?
               ORDER BY is_featured DESC, is_mirror DESC,
                 CASE quality WHEN 'A' THEN 0 WHEN 'B' THEN 1 WHEN 'C' THEN 2
                              WHEN 'D' THEN 3 WHEN 'E' THEN 4 ELSE 5 END,
                 CASE WHEN call_type LIKE '%song%' THEN 0 ELSE 1 END,
                 length_sec DESC
               LIMIT ?""",
            arrayOf(speciesId, limit.toString())
        ).use { c ->
            while (c.moveToNext()) {
                out += BirdCall(
                    id = "pack-${c.dbl("id")?.toLong() ?: 0}",
                    speciesId = speciesId,
                    source = c.str("source") ?: "",
                    recordist = c.str("recordist"),
                    license = c.str("license"),
                    quality = c.str("quality"),
                    callType = c.str("call_type"),
                    lengthSec = c.dbl("length_sec"),
                    country = c.str("country"),
                    recordedDate = c.str("recorded_date"),
                    fileUrl = c.str("file_url"),
                    mirrorUrl = c.str("mirror_url"),
                    sonoUrl = c.str("sono_url"),
                    pageUrl = c.str("page_url"),
                    isFeatured = (c.dbl("is_featured") ?: 0.0) > 0.5,
                )
            }
        }
        return out
    }

    fun bestCall(speciesId: String): BirdCall? =
        calls(speciesId, 50).firstOrNull { it.playUrl != null }

    /** Same-genus species in taxonomy order (detail 相似物种， P1 —
     *  same query as iOS BirdDatabase.congeners). */
    fun congeners(genus: String, excludeId: String, limit: Int = 12): List<SpeciesSummary> {
        val out = ArrayList<SpeciesSummary>()
        db.rawQuery(
            "$summarySql WHERE s.genus = ? AND s.id != ? ORDER BY s.seq LIMIT ?",
            arrayOf(genus, excludeId, limit.toString())
        ).use { c -> while (c.moveToNext()) out += summary(c) }
        return out
    }

    fun notesZh(speciesId: String): NotesZh? {
        db.rawQuery(
            "SELECT impression, marks, sex_age, fun_fact FROM notes_zh WHERE species_id = ?",
            arrayOf(speciesId)
        ).use { c ->
            if (!c.moveToFirst()) return null
            val marksRaw = c.str("marks")
            val marks = try {
                val arr = org.json.JSONArray(marksRaw ?: "[]")
                List(arr.length()) { arr.optString(it) }.filter { it.isNotBlank() }
            } catch (e: Exception) {
                emptyList()
            }
            return NotesZh(c.str("impression"), marks, c.str("sex_age"), c.str("fun_fact"))
        }
    }

    /** Species in the given AVONET habitats, most-recorded first
     *  (backs Discover's 按生境探索 chips, same query as iOS). */
    fun speciesByHabitats(habitats: List<String>, limit: Int = 6): List<SpeciesSummary> {
        if (habitats.isEmpty()) return emptyList()
        val marks = habitats.joinToString(",") { "?" }
        val out = ArrayList<SpeciesSummary>()
        db.rawQuery(
            """$summarySql
               JOIN traits t ON t.species_id = s.id
               WHERE t.habitat IN ($marks)
               ORDER BY s.xc_count DESC LIMIT ?""",
            arrayOf(*habitats.toTypedArray(), limit.toString())
        ).use { c -> while (c.moveToNext()) out += summary(c) }
        return out
    }
}
