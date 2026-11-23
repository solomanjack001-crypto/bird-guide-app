import Foundation

/// The bird stickers we redrew ourselves （自制贴纸， 2026-11-23):
/// the huashu-bird-sticker images the app originally shipped are
/// PolyForm Shield licensed with a no-competing-products clause,
/// so a species may only be shown as a sticker once OUR redraw of
/// it exists. This store holds that species set, delivered as a
/// small manifest: the bundled seed (own_stickers_seed.json) at
/// first launch, a persisted copy afterwards, and a background
/// refresh from the server that replaces it whenever the remote
/// version is newer — so newly finished batches light up without
/// an app update. Every other species falls back to its real
/// photos (see the display chain on SpeciesSummary/SpeciesDetail).
struct OwnStickerManifest: Codable {
    let version: Int
    let species: [String]
}

final class OwnStickerStore: ObservableObject {
    @Published private(set) var speciesIDs: Set<String> = []
    private(set) var version: Int = 0

    private let defaultsKey = "ownstickers.manifest.v1"
    private static let remoteURL = URL(string: "https://tangoai.club/birds/own-stickers.json")!
    private static let base = "https://tangoai.club/birds"

    init() {
        if let data = UserDefaults.standard.data(forKey: defaultsKey),
           let m = try? JSONDecoder().decode(OwnStickerManifest.self, from: data) {
            apply(m)
        } else if let url = Bundle.main.url(forResource: "own_stickers_seed", withExtension: "json"),
                  let data = try? Data(contentsOf: url),
                  let m = try? JSONDecoder().decode(OwnStickerManifest.self, from: data) {
            apply(m)
        }
    }

    private func apply(_ m: OwnStickerManifest) {
        version = m.version
        speciesIDs = Set(m.species)
    }

    func hasOwnSticker(_ speciesID: String) -> Bool {
        speciesIDs.contains(speciesID)
    }

    /// Background refresh (launched from BirdsApp): fetch the
    /// remote manifest; adopt + persist it only when its version
    /// is newer. Any failure keeps the current set, silently.
    func refresh() async {
        var comps = URLComponents(url: Self.remoteURL, resolvingAgainstBaseURL: false)
        comps?.queryItems = [URLQueryItem(name: "t", value: String(Int(Date().timeIntervalSince1970)))]
        guard let url = comps?.url,
              let (data, resp) = try? await URLSession.shared.data(from: url),
              (resp as? HTTPURLResponse)?.statusCode == 200,
              let m = try? JSONDecoder().decode(OwnStickerManifest.self, from: data),
              m.version > version else { return }
        await MainActor.run {
            apply(m)
            UserDefaults.standard.set(data, forKey: defaultsKey)
        }
    }

    // MARK: - URLs (own redraws only; the third-party library's
    // paths are gone from the app entirely)

    func fullURL(orderEn: String, familyEn: String, speciesID: String) -> String {
        "\(Self.base)/own-stickers/\(orderEn)/\(familyEn)/\(speciesID).webp"
    }

    func thumbURL(orderEn: String, familyEn: String, speciesID: String) -> String {
        "\(Self.base)/own-stickers-thumb/\(orderEn)/\(familyEn)/\(speciesID).webp"
    }
}

// MARK: - Display chain

extension SpeciesSummary {
    /// The one image a species may be shown with （泉 2026-11-23):
    /// our own sticker when we have redrawn the species, else its
    /// first real photo, else nil — the views render the mist-teal
    /// silhouette placeholder for nil.
    func displayImageURL(own: OwnStickerStore) -> String? {
        if own.hasOwnSticker(id), let orderEn, let familyEn {
            return own.fullURL(orderEn: orderEn, familyEn: familyEn, speciesID: id)
        }
        return firstPhotoURL
    }
}

extension SpeciesDetail {
    /// Our redrawn sticker for this species, if one exists.
    func ownStickerURL(own: OwnStickerStore) -> String? {
        guard own.hasOwnSticker(summary.id) else { return nil }
        return own.fullURL(orderEn: orderEn, familyEn: familyEn, speciesID: summary.id)
    }

    /// Single-image slots (paywall preview, recording rows): the
    /// own sticker when present, else the first photo, else nil.
    func displayImageURL(own: OwnStickerStore) -> String? {
        ownStickerURL(own: own) ?? photos.first?.url
    }
}
