import Foundation
import SQLite3

private let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

/// Recording list filter (spec 02 §3.4): single-select chips.
enum CallFilter: String, CaseIterable {
    case all = "全部"
    case qualityA = "质量 A"
    case qualityB = "质量 B"
    case song = "鸣唱"
    case call = "鸣叫"
}

enum CallSort {
    case qualityFirst
    case newestFirst
}

/// Read-only access to the datapack's birds.sqlite.
/// All catalogue data lives here so the app works fully offline;
/// the backend only serves small dynamic payloads.
final class BirdDatabase {
    private var db: OpaquePointer?
    /// Datapack v1.2+ adds calls.recorded_date; older packs lack it.
    private var hasRecordedDate = false
    /// Datapack v1.3+ adds species.xc_count (total XC recordings per species).
    private var hasXcCount = false
    /// Datapack v1.3+ adds calls.mirror_url / is_mirror (self-hosted picks).
    private var hasMirror = false
    /// Datapack v1.5+ adds the photos table (real-photo gallery).
    private var hasPhotos = false
    /// Species common names in the UI language, from the `names`
    /// table (46 languages). Loaded only when the UI language is
    /// neither zh-Hans nor en — those two read the species columns.
    private let nameLang = AppLanguage.packNameLang
    private var localizedNames: [String: String]? = nil

    init?(path: String) {
        guard sqlite3_open_v2(path, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK else {
            sqlite3_close(db)
            return nil
        }
        // sqlite3_open is lazy: a truncated or non-database file (e.g. a
        // half-written pack from an interrupted first install) opens
        // "successfully" and only fails at query time with
        // "file is not a database". Validate with a real read so callers
        // can treat a bad pack as missing and re-download it.
        let speciesRows = query("SELECT COUNT(*) AS n FROM species")
        guard let n = speciesRows.first?["n"] as? Int64, n > 0 else {
            sqlite3_close(db)
            db = nil
            return nil
        }
        hasRecordedDate = query("PRAGMA table_info(calls)").contains { str($0, "name") == "recorded_date" }
        hasXcCount = query("PRAGMA table_info(species)").contains { str($0, "name") == "xc_count" }
        let callCols = query("PRAGMA table_info(calls)")
        hasMirror = callCols.contains { str($0, "name") == "mirror_url" }
        hasPhotos = !query("PRAGMA table_info(photos)").isEmpty
        if nameLang != "zh-Hans", nameLang != "en" {
            var map: [String: String] = [:]
            for row in query("SELECT species_id, name FROM names WHERE lang = ?", [nameLang]) {
                if let id = str(row, "species_id"), let name = str(row, "name") {
                    map[id] = name
                }
            }
            localizedNames = map
        }
    }

    deinit { sqlite3_close(db) }

    // MARK: - Low-level query

    private func query(_ sql: String, _ params: [String] = []) -> [[String: Any]] {
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return [] }
        defer { sqlite3_finalize(stmt) }
        for (i, p) in params.enumerated() {
            sqlite3_bind_text(stmt, Int32(i + 1), p, -1, SQLITE_TRANSIENT)
        }
        var rows: [[String: Any]] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            var row: [String: Any] = [:]
            for col in 0..<sqlite3_column_count(stmt) {
                let name = String(cString: sqlite3_column_name(stmt, col))
                switch sqlite3_column_type(stmt, col) {
                case SQLITE_TEXT:
                    row[name] = String(cString: sqlite3_column_text(stmt, col))
                case SQLITE_INTEGER:
                    row[name] = sqlite3_column_int64(stmt, col)
                case SQLITE_FLOAT:
                    row[name] = sqlite3_column_double(stmt, col)
                default:
                    break
                }
            }
            rows.append(row)
        }
        return rows
    }

    private func str(_ row: [String: Any], _ key: String) -> String? {
        row[key] as? String
    }
    private func dbl(_ row: [String: Any], _ key: String) -> Double? {
        if let d = row[key] as? Double { return d }
        if let i = row[key] as? Int64 { return Double(i) }
        return nil
    }

    // MARK: - Browse

    func orderGroups() -> [TaxonGroup] {
        query("""
            SELECT order_en, order_zh, COUNT(*) AS n FROM species
            GROUP BY order_en ORDER BY MIN(seq)
            """).map {
            TaxonGroup(nameEn: str($0, "order_en") ?? "", nameZh: str($0, "order_zh"),
                       count: Int(dbl($0, "n") ?? 0))
        }
    }

    func familyGroups(orderEn: String) -> [TaxonGroup] {
        query("""
            SELECT family_en, family_zh, COUNT(*) AS n FROM species
            WHERE order_en = ? GROUP BY family_en ORDER BY MIN(seq)
            """, [orderEn]).map {
            TaxonGroup(nameEn: str($0, "family_en") ?? "", nameZh: str($0, "family_zh"),
                       count: Int(dbl($0, "n") ?? 0))
        }
    }

    func species(inFamily familyEn: String) -> [SpeciesSummary] {
        query(enrichedSpeciesSQL + " WHERE s.family_en = ? ORDER BY s.seq", [familyEn])
            .map { summary(from: $0) }
    }

    func species(inFamily familyEn: String, limit: Int) -> [SpeciesSummary] {
        query(enrichedSpeciesSQL + " WHERE s.family_en = ? ORDER BY s.seq LIMIT \(limit)", [familyEn])
            .map { summary(from: $0) }
    }

    /// Most-recorded species first — the 发现「热门鸟鸣」pool.
    func topSpeciesByCalls(limit: Int) -> [SpeciesSummary] {
        let order = hasXcCount ? "s.xc_count DESC" : "call_count DESC"
        return query(enrichedSpeciesSQL + " ORDER BY \(order) LIMIT \(limit)")
            .map { summary(from: $0) }
    }

    /// Species in the given AVONET habitats, most-recorded first —
    /// backs the 发现「按生境探索」chips.
    func species(habitats: [String], limit: Int) -> [SpeciesSummary] {
        guard !habitats.isEmpty else { return [] }
        let marks = habitats.map { _ in "?" }.joined(separator: ",")
        let order = hasXcCount ? "s.xc_count DESC" : "call_count DESC"
        return query(enrichedSpeciesSQL + """
             JOIN traits t ON t.species_id = s.id
             WHERE t.habitat IN (\(marks)) ORDER BY \(order) LIMIT \(limit)
            """, habitats).map { summary(from: $0) }
    }

    /// Real photos for the detail gallery (datapack v1.5+); empty on
    /// older packs, where the gallery falls back to the own sticker
    /// (when we have redrawn the species) or the silhouette.
    func photos(for speciesId: String) -> [BirdPhoto] {
        guard hasPhotos else { return [] }
        return query("""
            SELECT idx, file, source, author, license, license_url, page_url
            FROM photos WHERE species_id = ? ORDER BY idx
            """, [speciesId]).map {
            let file = str($0, "file") ?? ""
            return BirdPhoto(
                id: "\(speciesId)-\(Int(dbl($0, "idx") ?? 0))",
                url: "https://tangoai.club/birds/photos/\(speciesId)/\(file)",
                author: str($0, "author"),
                license: str($0, "license"),
                licenseURL: str($0, "license_url"),
                pageURL: str($0, "page_url"),
                source: str($0, "source"))
        }
    }

    func search(_ text: String, limit: Int = 120) -> [SpeciesSummary] {
        let like = "%\(text)%"
        var sql = enrichedSpeciesSQL + """
             WHERE s.name_zh LIKE ? OR s.name_en LIKE ? OR s.scientific_name LIKE ? OR s.pinyin LIKE ?
            """
        var params = [like, like, like, like]
        if localizedNames != nil {
            // Also match common names in the UI language.
            sql += " OR s.id IN (SELECT species_id FROM names WHERE lang = ? AND name LIKE ?)"
            params += [nameLang, like]
        }
        sql += " ORDER BY s.seq LIMIT \(limit)"
        return query(sql, params).map { summary(from: $0) }
    }

    func summary(for speciesId: String) -> SpeciesSummary? {
        query(enrichedSpeciesSQL + " WHERE s.id = ?", [speciesId]).first.map { summary(from: $0) }
    }

    /// Species that have a featured call (the curated set behind 今日精选/猜叫声).
    func featuredSpecies() -> [SpeciesSummary] {
        query(enrichedSpeciesSQL + """
             WHERE s.id IN (SELECT species_id FROM calls WHERE is_featured = 1)
             ORDER BY s.seq
            """).map { summary(from: $0) }
    }

    func randomSpeciesWithCall() -> SpeciesSummary? {
        query(enrichedSpeciesSQL + """
             WHERE s.id IN (SELECT species_id FROM calls WHERE file_url IS NOT NULL)
             ORDER BY RANDOM() LIMIT 1
            """).map { summary(from: $0) }.first
    }

    /// Same-genus species in taxonomy order (detail 相似物种）.
    func congeners(genus: String, exclude speciesId: String, limit: Int = 12) -> [SpeciesSummary] {
        query(enrichedSpeciesSQL + " WHERE s.genus = ? AND s.id != ? ORDER BY s.seq LIMIT \(limit)",
              [genus, speciesId]).map { summary(from: $0) }
    }

    /// Same-family species that do have recordings (empty-state fallback, spec §3.3).
    func relatedWithCalls(familyEn: String, exclude speciesId: String, limit: Int = 3) -> [SpeciesSummary] {
        query(enrichedSpeciesSQL + """
             WHERE s.family_en = ? AND s.id != ?
               AND s.id IN (SELECT species_id FROM calls WHERE file_url IS NOT NULL)
             ORDER BY s.seq LIMIT \(limit)
            """, [familyEn, speciesId]).map { summary(from: $0) }
    }

    private var enrichedSpeciesSQL: String {
        // xc_count exists only in datapack v1.3+; fall back to NULL there.
        // The first-photo file rides along (v1.5+) so list surfaces can
        // run the display chain (own sticker → photo → silhouette)
        // without a per-row photo query. The pack's stickers table is
        // no longer read: its cdn_url points at the third-party
        // library we may not ship (2026-11-23); own-sticker URLs are
        // built from the taxonomy columns instead (OwnStickers.swift).
        """
        SELECT s.id, s.name_zh, s.name_en, s.scientific_name, s.order_en, s.family_en, s.family_zh,
               cv.iucn AS iucn,
               \(hasXcCount ? "s.xc_count" : "NULL") AS xc_count,
               \(hasPhotos ? "(SELECT p.file FROM photos p WHERE p.species_id = s.id ORDER BY p.idx LIMIT 1)" : "NULL") AS first_photo_file,
               (SELECT COUNT(*) FROM calls c WHERE c.species_id = s.id) AS call_count
        FROM species s
        LEFT JOIN conservation cv ON cv.species_id = s.id
        """
    }

    private func summary(from row: [String: Any]) -> SpeciesSummary {
        let id = str(row, "id") ?? ""
        return SpeciesSummary(id: id,
                       nameZh: str(row, "name_zh"),
                       nameEn: str(row, "name_en") ?? "",
                       nameLocal: localizedNames?[id],
                       scientificName: str(row, "scientific_name") ?? "",
                       iucn: str(row, "iucn"),
                       orderEn: str(row, "order_en"),
                       firstPhotoURL: str(row, "first_photo_file").map {
                           "https://tangoai.club/birds/photos/\(id)/\($0)"
                       },
                       callCount: Int(dbl(row, "call_count") ?? 0),
                       xcCount: Int(dbl(row, "xc_count") ?? 0),
                       familyZh: str(row, "family_zh"),
                       familyEn: str(row, "family_en"))
    }

    // MARK: - Calls

    func callCount(for speciesId: String, filter: CallFilter = .all) -> Int {
        let (whereClause, params) = filterClause(filter, speciesId: speciesId)
        return Int(dbl(query("SELECT COUNT(*) AS n FROM calls WHERE \(whereClause)", params).first ?? [:], "n") ?? 0)
    }

    func calls(for speciesId: String, filter: CallFilter = .all,
               sort: CallSort = .qualityFirst, limit: Int = 10, offset: Int = 0) -> [BirdCall] {
        let (whereClause, params) = filterClause(filter, speciesId: speciesId)
        let order: String
        switch sort {
        case .qualityFirst:
            order = """
                is_featured DESC, \(hasMirror ? "is_mirror DESC," : "")
                CASE quality WHEN 'A' THEN 0 WHEN 'B' THEN 1 WHEN 'C' THEN 2
                             WHEN 'D' THEN 3 WHEN 'E' THEN 4 ELSE 5 END,
                CASE WHEN call_type LIKE '%song%' THEN 0 ELSE 1 END,
                length_sec DESC
                """
        case .newestFirst:
            order = hasRecordedDate ? "recorded_date DESC, is_featured DESC" : "is_featured DESC, id DESC"
        }
        return query("""
            SELECT * FROM calls WHERE \(whereClause)
            ORDER BY \(order) LIMIT \(limit) OFFSET \(offset)
            """, params).map { call(from: $0) }
    }

    /// The single best playable call for quick actions （随机听一鸟 / 列表播放）.
    func bestCall(for speciesId: String) -> BirdCall? {
        calls(for: speciesId, limit: 50).first { $0.playURL != nil }
    }

    private func filterClause(_ filter: CallFilter, speciesId: String) -> (String, [String]) {
        switch filter {
        case .all: return ("species_id = ?", [speciesId])
        case .qualityA: return ("species_id = ? AND quality = 'A'", [speciesId])
        case .qualityB: return ("species_id = ? AND quality = 'B'", [speciesId])
        case .song: return ("species_id = ? AND call_type LIKE '%song%'", [speciesId])
        case .call: return ("species_id = ? AND call_type LIKE '%call%'", [speciesId])
        }
    }

    private func call(from row: [String: Any]) -> BirdCall {
        BirdCall(id: Int(dbl(row, "id") ?? 0),
                 speciesId: str(row, "species_id") ?? "",
                 source: str(row, "source") ?? "",
                 sourceRecordingId: str(row, "source_recording_id") ?? "",
                 recordist: str(row, "recordist"),
                 license: str(row, "license") ?? "",
                 licenseURL: str(row, "license_url"),
                 quality: str(row, "quality"),
                 callType: str(row, "call_type"),
                 sonoURL: str(row, "sono_url"),
                 mirrorURL: str(row, "mirror_url"),
                 isMirror: (dbl(row, "is_mirror") ?? 0) > 0,
                 lengthSec: dbl(row, "length_sec"),
                 country: str(row, "country"),
                 recordedDate: str(row, "recorded_date"),
                 fileURL: str(row, "file_url"),
                 pageURL: str(row, "page_url"),
                 isFeatured: (dbl(row, "is_featured") ?? 0) > 0)
    }

    // MARK: - Detail

    func detail(for speciesId: String) -> SpeciesDetail? {
        guard let s = query("SELECT * FROM species WHERE id = ?", [speciesId]).first,
              let sum = summary(for: speciesId) else { return nil }
        let t = query("SELECT * FROM traits WHERE species_id = ?", [speciesId]).first
        let c = query("SELECT * FROM conservation WHERE species_id = ?", [speciesId]).first
        let n = query("SELECT * FROM notes_zh WHERE species_id = ?", [speciesId]).first

        var note: FieldNote?
        if let n {
            var marks: [String] = []
            if let raw = str(n, "marks"),
               let data = raw.data(using: .utf8),
               let arr = try? JSONSerialization.jsonObject(with: data) as? [String] {
                marks = arr
            }
            note = FieldNote(impression: str(n, "impression"), marks: marks,
                             sexAge: str(n, "sex_age"), funFact: str(n, "fun_fact"))
        }

        var result = SpeciesDetail(
            summary: sum,
            authority: str(s, "authority"),
            orderEn: str(s, "order_en") ?? "", orderZh: str(s, "order_zh"),
            familyEn: str(s, "family_en") ?? "", familyZh: str(s, "family_zh"),
            genus: str(s, "genus"), pinyin: str(s, "pinyin"),
            rangeZh: str(s, "range_zh"), rangeText: str(s, "range_text"),
            rangeBreedingRegion: str(s, "range_breeding_region"),
            wikipediaZh: str(s, "wikipedia_zh"),
            massG: t.flatMap { dbl($0, "mass_g") },
            wingMM: t.flatMap { dbl($0, "wing_mm") },
            tailMM: t.flatMap { dbl($0, "tail_mm") },
            tarsusMM: t.flatMap { dbl($0, "tarsus_mm") },
            beakCulmenMM: t.flatMap { dbl($0, "beak_culmen_mm") },
            beakWidthMM: t.flatMap { dbl($0, "beak_width_mm") },
            beakDepthMM: t.flatMap { dbl($0, "beak_depth_mm") },
            handWingIndex: t.flatMap { dbl($0, "hand_wing_index") },
            habitat: t.flatMap { str($0, "habitat") },
            habitatDensity: t.flatMap { dbl($0, "habitat_density") }.map { Int($0) },
            migration: t.flatMap { str($0, "migration") },
            trophicNiche: t.flatMap { str($0, "trophic_niche") },
            trophicLevel: t.flatMap { str($0, "trophic_level") },
            primaryLifestyle: t.flatMap { str($0, "primary_lifestyle") },
            iucn: c.flatMap { str($0, "iucn") },
            cites: c.flatMap { str($0, "cites") },
            chinaProtection: c.flatMap { str($0, "china_protection") },
            note: note,
            calls: calls(for: speciesId, limit: 10),
            callCount: callCount(for: speciesId))
        if hasXcCount, let xc = dbl(s, "xc_count") {
            result.xcCount = Int(xc)
        }
        result.ebirdCode = str(s, "ebird")
        result.avibaseID = str(s, "avibase")
        result.gbifID = str(s, "gbif") ?? dbl(s, "gbif").map { String(Int($0)) }
        result.wikidataID = str(s, "wikidata")
        result.photos = photos(for: speciesId)
        result.subspecies = query(
            "SELECT name, authority, range_text FROM subspecies WHERE species_id = ? ORDER BY name",
            [speciesId]).map {
            Subspecies(name: "\(sum.scientificName) \(str($0, "name") ?? "")",
                       authority: str($0, "authority"),
                       rangeText: str($0, "range_text"))
        }
        return result
    }

    // MARK: - Credits

    func sources() -> [SourceCredit] {
        query("SELECT * FROM sources ORDER BY source_id").map {
            SourceCredit(id: str($0, "source_id") ?? "",
                         name: str($0, "name") ?? "",
                         kind: str($0, "kind") ?? "",
                         license: str($0, "license") ?? "",
                         attribution: str($0, "attribution") ?? "",
                         url: str($0, "url"))
        }
    }
}
