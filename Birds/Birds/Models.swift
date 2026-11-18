import Foundation

/// A taxonomy grouping row (order or family) with a species count.
struct TaxonGroup: Identifiable, Hashable {
    let nameEn: String
    let nameZh: String?
    let count: Int
    var id: String { nameEn }
    var displayName: String { nameZh ?? nameEn }
}

struct SpeciesSummary: Identifiable, Hashable {
    let id: String
    let nameZh: String?
    let nameEn: String
    let scientificName: String
    // Enrichment (present when loaded via the joined queries)
    var iucn: String? = nil
    var stickerURL: String? = nil
    var callCount: Int = 0
    var familyZh: String? = nil
    var familyEn: String? = nil

    var displayName: String { nameZh ?? nameEn }
    var hasCalls: Bool { callCount > 0 }
}

struct BirdCall: Identifiable {
    let id: Int
    let speciesId: String
    let source: String
    let sourceRecordingId: String
    let recordist: String?
    let license: String
    let licenseURL: String?
    let quality: String?
    let callType: String?
    let lengthSec: Double?
    let country: String?
    let recordedDate: String?
    let fileURL: String?
    let pageURL: String?
    let isFeatured: Bool

    var sourceName: String { source == "xeno-canto" ? "xeno-canto" : "iNaturalist" }

    /// 「录音 #XC123456 · CC BY-NC 4.0 · 记录者 ©name」 (spec 02 §5.3)
    var licenseLine: String {
        var parts: [String] = []
        if source == "xeno-canto" {
            parts.append("录音 #XC\(sourceRecordingId)")
        } else {
            parts.append("录音 \(sourceName) #\(sourceRecordingId)")
        }
        if !license.isEmpty { parts.append(license) }
        if let recordist, !recordist.isEmpty { parts.append("记录者 ©\(recordist)") }
        return parts.joined(separator: " · ")
    }

    var lengthText: String? {
        guard let lengthSec else { return nil }
        let s = Int(lengthSec.rounded())
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}

struct FieldNote {
    let impression: String?
    let marks: [String]
    let sexAge: String?
    let funFact: String?
}

struct SpeciesDetail {
    let summary: SpeciesSummary
    let authority: String?
    let orderEn: String
    let orderZh: String?
    let familyEn: String
    let familyZh: String?
    let genus: String?
    let pinyin: String?
    let rangeZh: String?
    let rangeText: String?
    let wikipediaZh: String?
    // traits (AVONET)
    let massG: Double?
    let wingMM: Double?
    let tailMM: Double?
    let tarsusMM: Double?
    let habitat: String?
    let migration: String?
    let trophicNiche: String?
    // conservation
    let iucn: String?
    let cites: String?
    let chinaProtection: String?
    // sticker
    let stickerURL: String?
    // notes + calls (calls holds the top recordings by quality)
    let note: FieldNote?
    let calls: [BirdCall]
    let callCount: Int
}

struct SourceCredit: Identifiable {
    let id: String
    let name: String
    let kind: String
    let license: String
    let attribution: String
    let url: String?
}
