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
    var displayName: String { nameZh ?? nameEn }
}

struct BirdCall: Identifiable {
    let id: Int
    let source: String
    let recordist: String?
    let license: String
    let callType: String?
    let fileURL: String?
    let pageURL: String?
    let isFeatured: Bool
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
    let habitat: String?
    let migration: String?
    let trophicNiche: String?
    // conservation
    let iucn: String?
    let cites: String?
    let chinaProtection: String?
    // sticker
    let stickerURL: String?
    // notes + calls
    let note: FieldNote?
    let calls: [BirdCall]
}

struct SourceCredit: Identifiable {
    let id: String
    let name: String
    let kind: String
    let license: String
    let attribution: String
    let url: String?
}
