import Foundation

/// A taxonomy grouping row (order or family) with a species count.
struct TaxonGroup: Identifiable, Hashable {
    let nameEn: String
    let nameZh: String?
    let count: Int
    var id: String { nameEn }
    /// Chinese UI shows the Chinese taxon name; every other language
    /// shows the scientific (Latin) name, the international standard
    /// for orders and families.
    var displayName: String { AppLanguage.isChinese ? (nameZh ?? nameEn) : nameEn }
}

struct SpeciesSummary: Identifiable, Hashable {
    let id: String
    let nameZh: String?
    let nameEn: String
    /// Common name in the UI language, from the datapack `names`
    /// table (nil for zh-Hans / en, which read the species columns).
    var nameLocal: String? = nil
    let scientificName: String
    // Enrichment (present when loaded via the joined queries)
    var iucn: String? = nil
    /// Taxonomy path segments, used to build the own-sticker URL.
    var orderEn: String? = nil
    /// First real photo (datapack v1.5+ photos table), the display
    /// fallback for species we have not redrawn a sticker for.
    var firstPhotoURL: String? = nil
    var callCount: Int = 0
    /// Total recordings on xeno-canto (datapack v1.3+); 0 when unknown.
    var xcCount: Int = 0
    /// Count shown on cards: what the app can actually list — the
    /// full list is capped at 30 per species （泉 2026-11-21), so the
    /// raw XC archive total (thousands) is never displayed.
    var displayCallCount: Int { xcCount > 0 ? min(xcCount, 30) : callCount }
    var familyZh: String? = nil
    var familyEn: String? = nil

    /// Name in the UI language: localized name first, then Chinese
    /// (for Chinese UI) or English as the universal fallback.
    var displayName: String {
        if AppLanguage.isChinese { return nameLocal ?? nameZh ?? nameEn }
        return nameLocal ?? nameEn
    }
    var familyDisplay: String? {
        AppLanguage.isChinese ? (familyZh ?? familyEn) : (familyEn ?? familyZh)
    }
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
    var sonoURL: String? = nil
    /// Self-hosted mirror of this recording (datapack v1.3+, featured
    /// picks only); playback prefers it over the xeno-canto original.
    var mirrorURL: String? = nil
    var isMirror: Bool = false
    let lengthSec: Double?
    let country: String?
    let recordedDate: String?
    let fileURL: String?
    let pageURL: String?
    let isFeatured: Bool

    var sourceName: String { source == "xeno-canto" ? "xeno-canto" : "iNaturalist" }

    /// A recording that exists only in the full xeno-canto list (via
    /// the backend proxy), not in the datapack. Negative id keeps it
    /// distinct from datapack rows in lists.
    static func remote(_ r: BirdsAPI.RemoteCalls.Recording, speciesId: String) -> BirdCall {
        BirdCall(
            id: -(Int(r.xc_id) ?? 0),
            speciesId: speciesId,
            source: "xeno-canto",
            sourceRecordingId: r.xc_id,
            recordist: r.recordist,
            license: r.license,
            licenseURL: r.license_url,
            quality: r.quality,
            callType: r.type,
            sonoURL: r.sono_url,
            mirrorURL: r.mirror_url,
            isMirror: r.mirror_url != nil,
            lengthSec: r.length_sec,
            country: r.country,
            recordedDate: r.date,
            fileURL: r.file_url,
            pageURL: r.page_url,
            isFeatured: false
        )
    }

    /// The URL playback should actually use (泉 2026-11-20: always
    /// via our own server): the static mirror when present, else our
    /// pull-through cache endpoint, which serves the file from
    /// tangoai.club once cached and only falls back to the source
    /// while xeno-canto's bot wall blocks server-side fetches.
    var playURL: String? {
        if let mirrorURL { return mirrorURL }
        if source == "xeno-canto", !sourceRecordingId.isEmpty,
           sourceRecordingId.allSatisfy({ $0.isNumber }) {
            return "https://tangoai.club/v1/xc/\(sourceRecordingId).mp3"
        }
        return fileURL
    }

    /// Sonogram URL in the data (our hosted copy when mirrored).
    /// NOTE: since 泉 2026-11-21 the app displays NO sonogram images
    /// anywhere — every recording strip and the player panel draw
    /// the native waveform bars instead. This stays as data plumbing
    /// (and 6,990 of the hosted files are HTML error pages anyway).
    var displaySonoURL: String? {
        if isMirror, !sourceRecordingId.isEmpty {
            return "https://tangoai.club/birds/sono/\(sourceRecordingId).png"
        }
        if let sonoURL, !sonoURL.contains("xeno-canto.org") {
            return sonoURL
        }
        return nil
    }

    /// Short reference shown in recording rows: 「XC7499」.
    var shortRef: String {
        source == "xeno-canto" ? "XC\(sourceRecordingId)" : "iNaturalist \(sourceRecordingId)"
    }

    /// Localized call-type label (prototype v2 TYPE_ZH mapping):
    /// ordered substring rules over the raw xeno-canto type string,
    /// labels resolved from the string catalog (calltype.* keys).
    var displayType: String {
        let s = (callType ?? "").lowercased()
        if s.isEmpty { return NSLocalizedString("calltype.recording", comment: "") }
        let rules: [(needle: String, key: String)] = [
            ("dawn song", "calltype.dawn"),
            ("begging", "calltype.begging"),
            ("alarm", "calltype.alarm"),
            ("flight", "calltype.flight"),
            ("song", "calltype.song"),
            ("call", "calltype.call"),
            ("drumming", "calltype.drumming"),
            ("wing", "calltype.wing"),
            ("mechanical", "calltype.mechanical"),
        ]
        for rule in rules where s.contains(rule.needle) {
            return NSLocalizedString(rule.key, comment: "")
        }
        let first = s.split(separator: ",").first.map { String($0).trimmingCharacters(in: .whitespaces) } ?? ""
        return first.isEmpty ? NSLocalizedString("calltype.recording", comment: "") : first
    }

    /// 「录音 #XC123456 · CC BY-NC 4.0 · 记录者 ©name」 (spec 02 §5.3),
    /// with the framing words localized.
    var licenseLine: String {
        var parts: [String] = []
        if source == "xeno-canto" {
            parts.append(String(localized: "录音 #XC\(sourceRecordingId)"))
        } else {
            parts.append(String(localized: "录音 \(sourceName) #\(sourceRecordingId)"))
        }
        if !license.isEmpty { parts.append(license) }
        if let recordist, !recordist.isEmpty { parts.append(String(localized: "记录者 ©\(recordist)")) }
        return parts.joined(separator: " · ")
    }

    var lengthText: String? {
        guard let lengthSec else { return nil }
        let s = Int(lengthSec.rounded())
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}

/// One real photo of a species (datapack v1.5+ photos table), hosted
/// on our own server; author + license ride along for the credit line.
struct BirdPhoto: Identifiable {
    let id: String
    let url: String
    let author: String?
    let license: String?
    let licenseURL: String?
    let pageURL: String?
    let source: String?

    /// 「照片 © 作者 · 来源 · 许可」 (detail gallery credit line).
    var creditLine: String {
        var parts: [String] = [String(localized: "照片")]
        if let author, !author.isEmpty { parts.append("© \(author)") }
        if let source, !source.isEmpty { parts.append(source) }
        if let license, !license.isEmpty { parts.append(license) }
        return parts.joined(separator: " · ")
    }
}

/// One subspecies row (AviList): trinomial name, authority, range prose.
struct Subspecies: Identifiable {
    let name: String
    let authority: String?
    let rangeText: String?
    var id: String { name }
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
    let rangeBreedingRegion: String?
    let wikipediaZh: String?
    // traits (AVONET)
    let massG: Double?
    let wingMM: Double?
    let tailMM: Double?
    let tarsusMM: Double?
    let beakCulmenMM: Double?
    let beakWidthMM: Double?
    let beakDepthMM: Double?
    let handWingIndex: Double?
    let habitat: String?
    let habitatDensity: Int?
    let migration: String?
    let trophicNiche: String?
    let trophicLevel: String?
    let primaryLifestyle: String?
    // conservation
    let iucn: String?
    let cites: String?
    let chinaProtection: String?
    // notes + calls (calls holds the top recordings by quality)
    let note: FieldNote?
    let calls: [BirdCall]
    let callCount: Int
    /// Total recordings of this species on xeno-canto (datapack v1.3+).
    var xcCount: Int? = nil
    /// Recordings the app can actually list for this species: the XC
    /// total capped at the 30-per-species list limit （泉 2026-11-21),
    /// else the pack pick count.
    var availableCallCount: Int {
        if let xc = xcCount, xc > 0 { return min(xc, 30) }
        return callCount
    }
    /// External database ids (species table), backing the
    /// 外部资料 link rows; nil when the species has no entry there.
    var ebirdCode: String? = nil
    var avibaseID: String? = nil
    var gbifID: String? = nil
    var wikidataID: String? = nil
    /// Real photos for the gallery (datapack v1.5+); empty before that.
    var photos: [BirdPhoto] = []
    /// Subspecies list (AviList); ~4,993 species have any.
    var subspecies: [Subspecies] = []

    // Language-aware display fields: Chinese UI prefers the Chinese
    // values; every other language prefers the English ones.
    var orderDisplay: String { AppLanguage.isChinese ? (orderZh ?? orderEn) : orderEn }
    var familyDisplay: String { AppLanguage.isChinese ? (familyZh ?? familyEn) : familyEn }
    var rangeDisplay: String? {
        AppLanguage.isChinese ? (rangeZh ?? rangeText) : (rangeText ?? rangeZh)
    }
}

struct SourceCredit: Identifiable {
    let id: String
    let name: String
    let kind: String
    let license: String
    let attribution: String
    let url: String?
}
