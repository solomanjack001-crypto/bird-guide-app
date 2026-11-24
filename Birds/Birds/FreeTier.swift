import Foundation
import StoreKit

/// Free-tier species （泉 2026-11-22 定稿 34 种，
/// docs/free-tier-list-draft.md): their photos and recordings are
/// fully open to everyone. Every other species shows a single
/// preview image (own sticker → first photo → silhouette) and
/// the basic data (taxonomy / measurements / notes / eco /
/// range) until the full version is bought; the photo set and
/// recordings sit behind the paywall.
enum FreeTier {
    static let speciesIDs: Set<String> = [
        "Passer_montanus", "Pica_serica", "Upupa_epops", "Hirundo_rustica",
        "Turdus_mandarinus", "Parus_cinereus", "Spilopelia_chinensis",
        "Pycnonotus_sinensis", "Pycnonotus_jocosus", "Garrulax_canorus",
        "Acridotheres_cristatellus", "Motacilla_alba", "Zosterops_simplex",
        "Cuculus_canorus", "Cyanopica_cyanus", "Spodiopsar_sericeus",
        "Alcedo_atthis", "Ardea_alba", "Ardea_cinerea", "Anas_platyrhynchos",
        "Urocissa_erythroryncha", "Phoenicurus_auroreus", "Saxicola_maurus",
        "Lonchura_striata", "Falco_tinnunculus", "Milvus_migrans",
        "Phylloscopus_inornatus", "Lonchura_punctulata", "Chloris_sinica",
        "Leiothrix_lutea", "Egretta_garzetta", "Aegithalos_glaucogularis",
        "Fulica_atra", "Elanus_caeruleus",
    ]

    static func isFree(_ id: String) -> Bool { speciesIDs.contains(id) }
}

/// Full-version entitlement: one non-consumable IAP
/// (club.tangoai.alcedo.full, 买断）. The unlocked flag is cached
/// in UserDefaults so gating is instant at launch; StoreKit's
/// current entitlements are the source of truth and re-checked
/// via refreshEntitlements() (launch, restore, purchase).
///
/// What views read (`unlocked`) is the StoreKit truth OR'd with
/// a separate DEBUG override flag: refreshEntitlements() only
/// ever reconciles the StoreKit side, so a manual debug flip
/// survives relaunches. The override can only be flipped from
/// the #if DEBUG toggle in MineView — release builds ship no
/// UI for it.
final class EntitlementStore: ObservableObject {
    @Published private(set) var unlocked: Bool
    /// DEBUG-only manual override, persisted separately from
    /// the StoreKit truth.
    @Published private(set) var debugUnlocked: Bool

    static let productID = "club.tangoai.alcedo.full"
    private let defaultsKey = "alcedo.fullUnlocked"
    private let debugDefaultsKey = "alcedo.debugUnlocked"
    /// StoreKit truth only; persisted under `defaultsKey`.
    private var storeKitTruth: Bool

    init() {
        let truth = UserDefaults.standard.bool(forKey: defaultsKey)
        let debug = UserDefaults.standard.bool(forKey: debugDefaultsKey)
        storeKitTruth = truth
        debugUnlocked = debug
        unlocked = truth || debug
    }

    private func recompute() {
        unlocked = storeKitTruth || debugUnlocked
    }

    /// Purchase / restore path: records the StoreKit side only.
    func setUnlocked(_ value: Bool) {
        storeKitTruth = value
        UserDefaults.standard.set(value, forKey: defaultsKey)
        recompute()
    }

    /// DEBUG override: persists the flag and re-evaluates
    /// `unlocked` immediately (no relaunch needed).
    func setDebugUnlocked(_ value: Bool) {
        debugUnlocked = value
        UserDefaults.standard.set(value, forKey: debugDefaultsKey)
        recompute()
    }

    /// Reconcile the cached flag with StoreKit: unlocked iff a
    /// verified, non-revoked transaction for the full-version
    /// product is among the current entitlements.
    func refreshEntitlements() async {
        var hasFull = false
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result else { continue }
            if transaction.productID == Self.productID,
               transaction.revocationDate == nil {
                hasFull = true
                break
            }
        }
        await MainActor.run {
            if hasFull != storeKitTruth { setUnlocked(hasFull) }
        }
    }
}
