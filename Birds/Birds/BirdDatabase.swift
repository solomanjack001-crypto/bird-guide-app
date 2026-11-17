import Foundation
import SQLite3

private let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

/// Read-only access to the datapack's birds.sqlite.
/// All catalogue data lives here so the app works fully offline;
/// the backend only serves small dynamic payloads.
final class BirdDatabase {
    private var db: OpaquePointer?

    init?(path: String) {
        guard sqlite3_open_v2(path, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK else {
            sqlite3_close(db)
            return nil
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
        query("""
            SELECT id, name_zh, name_en, scientific_name FROM species
            WHERE family_en = ? ORDER BY seq
            """, [familyEn]).map { summary(from: $0) }
    }

    func search(_ text: String) -> [SpeciesSummary] {
        let like = "%\(text)%"
        return query("""
            SELECT id, name_zh, name_en, scientific_name FROM species
            WHERE name_zh LIKE ? OR name_en LIKE ? OR scientific_name LIKE ? OR pinyin LIKE ?
            ORDER BY seq LIMIT 120
            """, [like, like, like, like]).map { summary(from: $0) }
    }

    func summary(for speciesId: String) -> SpeciesSummary? {
        query("""
            SELECT id, name_zh, name_en, scientific_name FROM species WHERE id = ?
            """, [speciesId]).first.map { summary(from: $0) }
    }

    private func summary(from row: [String: Any]) -> SpeciesSummary {
        SpeciesSummary(id: str(row, "id") ?? "",
                       nameZh: str(row, "name_zh"),
                       nameEn: str(row, "name_en") ?? "",
                       scientificName: str(row, "scientific_name") ?? "")
    }

    // MARK: - Detail

    func detail(for speciesId: String) -> SpeciesDetail? {
        guard let s = query("SELECT * FROM species WHERE id = ?", [speciesId]).first,
              let sum = summary(for: speciesId) else { return nil }
        let t = query("SELECT * FROM traits WHERE species_id = ?", [speciesId]).first
        let c = query("SELECT * FROM conservation WHERE species_id = ?", [speciesId]).first
        let st = query("SELECT cdn_url FROM stickers WHERE species_id = ?", [speciesId]).first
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

        let calls = query("""
            SELECT * FROM calls WHERE species_id = ?
            ORDER BY is_featured DESC, quality ASC
            """, [speciesId]).map {
            BirdCall(id: Int(dbl($0, "id") ?? 0),
                     source: str($0, "source") ?? "",
                     recordist: str($0, "recordist"),
                     license: str($0, "license") ?? "",
                     callType: str($0, "call_type"),
                     fileURL: str($0, "file_url"),
                     pageURL: str($0, "page_url"),
                     isFeatured: (dbl($0, "is_featured") ?? 0) > 0)
        }

        return SpeciesDetail(
            summary: sum,
            authority: str(s, "authority"),
            orderEn: str(s, "order_en") ?? "", orderZh: str(s, "order_zh"),
            familyEn: str(s, "family_en") ?? "", familyZh: str(s, "family_zh"),
            genus: str(s, "genus"), pinyin: str(s, "pinyin"),
            rangeZh: str(s, "range_zh"), rangeText: str(s, "range_text"),
            wikipediaZh: str(s, "wikipedia_zh"),
            massG: t.flatMap { dbl($0, "mass_g") },
            wingMM: t.flatMap { dbl($0, "wing_mm") },
            habitat: t.flatMap { str($0, "habitat") },
            migration: t.flatMap { str($0, "migration") },
            trophicNiche: t.flatMap { str($0, "trophic_niche") },
            iucn: c.flatMap { str($0, "iucn") },
            cites: c.flatMap { str($0, "cites") },
            chinaProtection: c.flatMap { str($0, "china_protection") },
            stickerURL: st.flatMap { str($0, "cdn_url") },
            note: note,
            calls: calls)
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
