import Kingfisher
import SwiftUI
import UIKit

/// 「晨雾青谷」design tokens (方案 A, selected 2026-11-19): glassmorphism
/// cards on a pale mint stage, 青碧 teal primary, 晨光琥珀 amber accent.
/// All colors are dynamic (light/dark) so views never branch on scheme.
/// Dark mode is the 夜巡 adaptation of the same system.
extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }

    /// Dynamic color that resolves per trait collection.
    static func dyn(_ light: UInt32, _ dark: UInt32) -> Color {
        dynA(light, 1, dark, 1)
    }

    /// Dynamic color with per-scheme alpha (glass fills / borders).
    static func dynA(_ light: UInt32, _ lightAlpha: Double, _ dark: UInt32, _ darkAlpha: Double) -> Color {
        Color(UIColor { traits in
            let darkMode = traits.userInterfaceStyle == .dark
            let hex = darkMode ? dark : light
            return UIColor(
                red: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255,
                alpha: CGFloat(darkMode ? darkAlpha : lightAlpha)
            )
        })
    }

    // Brand — 青碧
    static let moss = dyn(0x0E9F8F, 0x35CDB6)          // primary teal
    static let mossDeep = dyn(0x0B7E72, 0x0E9F8F)      // pressed / deep teal
    static let priBright = dyn(0x1CC7A8, 0x1CC7A8)     // gradient bright end
    static let mossTint = dyn(0xDFF2EE, 0x14332C)      // pale teal fill (pills)
    static let ochre = dyn(0xF5A524, 0xF7B955)         // 晨光琥珀 accent
    // Surfaces
    static let paperTop = dyn(0xEFF8F5, 0x0D1713)      // stage gradient top
    static let paperBottom = dyn(0xF9FBFA, 0x0A100E)   // stage gradient bottom
    static let paper = dyn(0xF2FAF7, 0x0C1411)         // flat fallback
    static let sideRail = dyn(0xEAF4EF, 0x101B17)      // guide order rail
    static let card = dyn(0xFFFFFF, 0x16211C)          // solid card surface
    static let glassFill = dynA(0xFFFFFF, 0.68, 0xFFFFFF, 0.08)   // glass card fill
    static let glassBorder = dynA(0xFFFFFF, 0.9, 0xFFFFFF, 0.14)  // glass card rim
    static let glassShadow = Color(red: 14 / 255, green: 110 / 255, blue: 100 / 255).opacity(0.10)
    static let ink = dyn(0x16302B, 0xEAF4F0)           // primary text
    static let inkSub = dyn(0x64837A, 0x8FAFA6)        // secondary text
    static let hairline = dyn(0xE3EFEA, 0x22332C)      // separators
    static let searchFill = dynA(0xFFFFFF, 0.68, 0xFFFFFF, 0.08)
    static let stickerBack = dyn(0xFFFFFF, 0x1E2B26)   // sticker container
    // Semantic
    static let warn = dyn(0xE9A23B, 0xF4C453)
    static let danger = dyn(0xD64545, 0xF07070)
    static let heart = Color(hex: 0xF07B5C)            // favorite heart (mock)
    /// Player sonogram well: deep green-black in both modes (mock #16211E).
    static let playerWell = Color(hex: 0x16211E)

    /// IUCN badge color, fixed semantics across color schemes.
    static func iucn(_ code: String?) -> Color {
        switch (code ?? "").uppercased() {
        case "LC": return Color(hex: 0x2E8B57)
        case "NT": return Color(hex: 0xD9A62E)
        case "VU": return Color(hex: 0xF08C2E)
        case "EN": return Color(hex: 0xE76F51)
        case "CR": return Color(hex: 0xD64545)
        case "EW", "EX": return Color(hex: 0x5C5A55)
        default: return Color(hex: 0x9A9C97)
        }
    }

    /// Recording quality badge: A teal-green → E gray.
    static func quality(_ q: String?) -> Color {
        switch (q ?? "").uppercased() {
        case "A": return dyn(0x0E9F8F, 0x35CDB6)
        case "B": return dyn(0x74A57F, 0x8FBC8F)
        case "C": return dyn(0xE9A23B, 0xF4C453)
        case "D": return dyn(0xE76F51, 0xF4A261)
        default: return dyn(0x9A9C97, 0x6B6862)
        }
    }
}

/// Brand gradients (mock: 今日之声 card, CTA / play buttons).
extension LinearGradient {
    static let todayCard = LinearGradient(
        colors: [Color(hex: 0x0FA898), Color(hex: 0x1CC7A8)],
        startPoint: .topLeading, endPoint: .bottomTrailing)
    static let cta = LinearGradient(
        colors: [Color(hex: 0x11B3A1), Color(hex: 0x0B8C7D)],
        startPoint: .leading, endPoint: .trailing)
    /// Icon-sourced deep sky (launch screen + welcome cover, 2026-11-20
    /// spec): the app icon's own vertical gradient, #009382 → #003F5E.
    static let skyDeep = LinearGradient(
        stops: [
            .init(color: Color(hex: 0x009382), location: 0),
            .init(color: Color(hex: 0x006571), location: 0.45),
            .init(color: Color(hex: 0x003F5E), location: 1),
        ],
        startPoint: .top, endPoint: .bottom)
    /// Amber CTA on the deep sky (welcome cover 开始探索）.
    static let amberCTA = LinearGradient(
        colors: [Color(hex: 0xFFC65C), Color(hex: 0xF5A424), Color(hex: 0xF08C1E)],
        startPoint: .leading, endPoint: .trailing)
    /// 青碧 → 晨光琥珀 brand flow (micro-interaction accents:
    /// quiz correct border, playing-state highlights).
    static let brandFlow = LinearGradient(
        colors: [Color.moss, Color.priBright, Color.ochre],
        startPoint: .topLeading, endPoint: .bottomTrailing)
}

/// IUCN badge label, localized: 「LC 无危」 / "LC Least Concern".
/// Values live in the string catalog under iucn.* keys.
func iucnLabel(_ code: String?) -> String {
    let c = (code ?? "").uppercased()
    guard ["LC", "NT", "VU", "EN", "CR", "EW", "EX"].contains(c) else { return code ?? "" }
    return NSLocalizedString("iucn.\(c)", comment: "")
}

/// AVONET habitat → localized label (detail 四宫格）.
/// Values live in the string catalog under habitat.* keys.
func habitatLabel(_ raw: String?) -> String? {
    guard let raw, !raw.isEmpty else { return raw }
    let key = "habitat.\(raw)"
    let value = NSLocalizedString(key, comment: "")
    return value == key ? raw : value
}

/// AVONET migration → localized label.
/// Values live in the string catalog under migration.* keys.
func migrationLabel(_ raw: String?) -> String? {
    guard let raw, !raw.isEmpty else { return raw }
    let key = "migration.\(raw)"
    let value = NSLocalizedString(key, comment: "")
    return value == key ? raw : value
}

/// AVONET trophic niche → localized label (catalog diet.* keys).
func dietLabel(_ raw: String?) -> String? {
    guard let raw, !raw.isEmpty else { return nil }
    let key = "diet.\(raw)"
    let value = NSLocalizedString(key, comment: "")
    return value == key ? raw : value
}

/// AVONET trophic level → localized label (catalog level.* keys).
func levelLabel(_ raw: String?) -> String? {
    guard let raw, !raw.isEmpty else { return nil }
    let key = "level.\(raw)"
    let value = NSLocalizedString(key, comment: "")
    return value == key ? raw : value
}

/// AVONET primary lifestyle → localized label (catalog lifestyle.* keys).
func lifestyleLabel(_ raw: String?) -> String? {
    guard let raw, !raw.isEmpty else { return nil }
    let key = "lifestyle.\(raw)"
    let value = NSLocalizedString(key, comment: "")
    return value == key ? raw : value
}

/// AVONET habitat density (1 open / 2 semi-open / 3 dense) → label
/// (catalog density.* keys).
func densityLabel(_ raw: Int?) -> String? {
    guard let raw, (1...3).contains(raw) else { return nil }
    let key = "density.\(raw)"
    let value = NSLocalizedString(key, comment: "")
    return value == key ? nil : value
}

/// AviList breeding-region code → localized label (catalog realm.* keys).
func realmLabel(_ code: String) -> String {
    let key = "realm.\(code)"
    let value = NSLocalizedString(key, comment: "")
    return value == key ? code : value
}

// MARK: - Eco profile （生态名片， 泉 2026-11-21)

extension SpeciesDetail {
    /// Realm codes from the pack's range_breeding_region ("PAL, OR").
    var realmCodes: [String] {
        guard let raw = rangeBreedingRegion else { return [] }
        return raw.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    /// Localized realm list for the 活动范围 row.
    var realmText: String? {
        let codes = realmCodes
        guard !codes.isEmpty else { return nil }
        return codes.map { realmLabel($0) }.joined(separator: AppLanguage.isChinese ? "、" : ", ")
    }

    /// Habitat row: habitat + density qualifier ("森林 · 郁闭").
    var habitatText: String? {
        let parts = [habitatLabel(habitat), densityLabel(habitatDensity)].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// Diet row: trophic level + niche ("食肉 · 主食无脊椎动物").
    /// An omnivore niche already says it all, so the level is dropped.
    var dietText: String? {
        let niche = dietLabel(trophicNiche)
        if trophicNiche == "Omnivore" { return niche }
        let parts = [levelLabel(trophicLevel), niche].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// Spread note （分布特点）: "广布种" or "仅分布于 X", derived
    /// conservatively from the range text — never an endemic claim the
    /// data cannot back. Chinese derives from range_zh (single named
    /// place after the realm prefix); other languages mirror the
    /// English range text ("endemic to …" / realm count).
    var spreadNote: String? {
        if AppLanguage.isChinese, let rz = rangeZh, let colon = rz.firstIndex(of: "：") {
            let spec = String(rz[rz.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
            if spec.contains("广泛分布") || realmCodes.count >= 4 {
                return String(localized: "广布种")
            }
            let separators = CharacterSet(charactersIn: "、至和，,；;（）()")
            let directionalOnly = spec.range(of: "^[东南西北中]+[部区]?$",
                                              options: .regularExpression) != nil
            if spec.count <= 12, !spec.isEmpty, !spec.contains("分布"),
               spec.rangeOfCharacter(from: separators) == nil, !directionalOnly {
                return String(format: String(localized: "仅分布于%@"), spec)
            }
            return nil
        }
        if let rt = rangeText,
           let m = rt.range(of: "endemic to ([^;,.(]+)",
                             options: [.regularExpression, .caseInsensitive]) {
            let place = String(rt[m]).dropFirst("endemic to ".count)
                .trimmingCharacters(in: .whitespaces)
            if !place.isEmpty {
                return String(format: String(localized: "仅分布于%@"), place)
            }
        }
        if realmCodes.count >= 4 {
            return String(localized: "广布种")
        }
        return nil
    }

    /// One-sentence templated intro composed from the AVONET fields.
    /// Chinese and English only; other languages show the fact rows.
    var ecoIntro: String? {
        if AppLanguage.isChinese {
            var clauses: [String] = []
            if let h = habitatLabel(habitat) { clauses.append("主要栖息于\(h)") }
            switch trophicNiche {
            case "Omnivore": clauses.append("食性广泛")
            case let n?:
                let food: [String: String] = [
                    "Invertivore": "昆虫等无脊椎动物", "Frugivore": "果实",
                    "Granivore": "种子和谷物", "Nectarivore": "花蜜",
                    "Aquatic predator": "鱼虾等水生动物", "Vertivore": "小型脊椎动物",
                    "Herbivore terrestrial": "植物茎叶", "Herbivore aquatic": "水生植物",
                    "Scavenger": "动物残体",
                ]
                if let f = food[n] { clauses.append("以\(f)为食") }
            default: break
            }
            switch primaryLifestyle {
            case "Insessorial": clauses.append("多在枝头活动")
            case "Terrestrial": clauses.append("多在地面活动")
            case "Aerial": clauses.append("多在空中活动")
            case "Aquatic": clauses.append("多在水域活动")
            default: break
            }
            switch migration {
            case "sedentary": clauses.append("为留鸟")
            case "migratory": clauses.append("为迁徙性候鸟")
            case "partially migratory": clauses.append("部分种群会迁徙")
            default: break
            }
            guard clauses.count >= 2 else { return nil }
            return clauses.joined(separator: "，") + "。"
        }
        if AppLanguage.uiCode.hasPrefix("en") {
            var clauses: [String] = []
            let habitatPhrase: [String: String] = [
                "Forest": "forests", "Woodland": "woodlands", "Shrubland": "shrubland",
                "Grassland": "grasslands", "Wetland": "wetlands", "Riverine": "riverbanks",
                "Coastal": "coasts", "Marine": "open seas", "Rock": "rocky terrain",
                "Desert": "deserts", "Human Modified": "farmland and settlements",
            ]
            if let raw = habitat, let p = habitatPhrase[raw] {
                clauses.append("Mainly inhabits \(p)")
            }
            switch trophicNiche {
            case "Omnivore": clauses.append("feeds on a wide variety of food")
            case let n?:
                let food: [String: String] = [
                    "Invertivore": "insects and other invertebrates", "Frugivore": "fruit",
                    "Granivore": "seeds and grain", "Nectarivore": "nectar",
                    "Aquatic predator": "fish and other aquatic animals",
                    "Vertivore": "small vertebrates",
                    "Herbivore terrestrial": "leaves and stems",
                    "Herbivore aquatic": "aquatic plants", "Scavenger": "carrion",
                ]
                if let f = food[n] { clauses.append("feeds on \(f)") }
            default: break
            }
            switch primaryLifestyle {
            case "Insessorial": clauses.append("mostly active among branches")
            case "Terrestrial": clauses.append("mostly active on the ground")
            case "Aerial": clauses.append("mostly active in the air")
            case "Aquatic": clauses.append("mostly active on water")
            default: break
            }
            switch migration {
            case "sedentary": clauses.append("a resident species")
            case "migratory": clauses.append("a migratory species")
            case "partially migratory": clauses.append("partially migratory")
            default: break
            }
            guard clauses.count >= 2 else { return nil }
            return clauses.joined(separator: "; ") + "."
        }
        return nil
    }
}

/// Small capsule badge (11pt medium).
struct Badge: View {
    let text: String
    let fill: Color
    var foreground: Color = .white

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .medium))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .foregroundStyle(foreground)
            .background(fill, in: Capsule())
    }
}

/// Sticker illustration in its white "pressed sticker" container.

/// Unified image placeholder (V1 雾青剪影, spec by 泉 2026-11-20):
/// pale mist gradient + the icon kingfisher as a mist silhouette,
/// breathing slowly, with a diagonal sheen sweeping across. The
/// silhouette rotation and sheen phase vary per species (seeded by
/// the image URL) so a grid of placeholders never looks stamped.
struct BirdPlaceholder: View {
    let seed: String
    var ratio: CGFloat = 0.78
    @State private var breathe = false
    @State private var sweep = false

    private var hash01: Double {
        var h = 0
        for u in seed.unicodeScalars {
            h = (h &* 31 &+ Int(u.value)) & 0x7fffffff
        }
        return Double(h % 1000) / 1000.0
    }

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            ZStack {
                LinearGradient(
                    stops: [
                        .init(color: Color(red: 0.914, green: 0.965, blue: 0.945), location: 0),
                        .init(color: Color(red: 0.847, green: 0.933, blue: 0.906), location: 0.48),
                        .init(color: Color(red: 0.812, green: 0.918, blue: 0.886), location: 1),
                    ],
                    startPoint: UnitPoint(x: 0.33, y: 0),
                    endPoint: UnitPoint(x: 0.67, y: 1))
                Image("BirdSilhouette")
                    .resizable()
                    .scaledToFit()
                    .frame(width: side * ratio)
                    .rotationEffect(.degrees((hash01 - 0.5) * 16))
                    .opacity(breathe ? 0.60 : 0.42)
                    .scaleEffect(breathe ? 1.03 : 1.0)
                Rectangle()
                    .fill(LinearGradient(
                        colors: [.white.opacity(0), .white.opacity(0.55), .white.opacity(0)],
                        startPoint: .leading, endPoint: .trailing))
                    .frame(width: geo.size.width * 0.34, height: geo.size.height * 1.9)
                    .transformEffect(CGAffineTransform(a: 1, b: 0, c: -0.32, d: 1, tx: 0, ty: 0))
                    .offset(x: sweep ? geo.size.width * 0.95 : -geo.size.width * 0.55)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
            .onAppear {
                withAnimation(.easeInOut(duration: 1.8)
                    .repeatForever(autoreverses: true)) { breathe = true }
                withAnimation(.easeInOut(duration: 1.32)
                    .repeatForever(autoreverses: false)
                    .delay(0.1 + hash01 * 2.0)) { sweep = true }
            }
        }
    }
}

struct StickerView: View {
    let urlString: String?
    var size: CGFloat = 56
    @State private var failed = false
    @State private var attempt = 0

    private var ratio: CGFloat { size >= 90 ? 0.78 : 0.84 }

    var body: some View {
        ZStack {
            if let urlString,
               let full = URL(string: urlString),
               let url = URL(string: urlString.replacingOccurrences(
                   of: "/birds/own-stickers/", with: "/birds/own-stickers-thumb/")) {
                // List-size views load the 360px server thumbnail of
                // our own stickers; photo URLs pass through unchanged
                // (the replacement simply does not match them).
                // Kingfisher memory+disk cache, downsampled decode.
                KFImage(url)
                    .alternativeSources([.network(full)])
                    .placeholder { BirdPlaceholder(seed: urlString, ratio: ratio) }
                    .setProcessor(DownsamplingImageProcessor(
                        size: CGSize(width: size, height: size)))
                    .onFailure { _ in failed = true }
                    .onSuccess { _ in failed = false }
                    .fade(duration: 0.3)
                    .resizable()
                    .scaledToFit()
                    .padding(size * 0.08)
                    .id(attempt)
                if failed && size >= 90 {
                    VStack {
                        Spacer()
                        Button("重试") {
                            failed = false
                            attempt += 1
                        }
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(Color.mossDeep)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 3.5)
                        .background(Capsule().fill(Color.white.opacity(0.88)))
                        .padding(.bottom, 6)
                    }
                }
            } else {
                BirdPlaceholder(seed: urlString ?? "none", ratio: ratio)
            }
        }
        .frame(width: size, height: size)
        .background(Color.stickerBack)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .strokeBorder(Color.hairline, lineWidth: 1))
    }
}

// MARK: - Responsive layout metrics

/// Width-driven layout values so the same screens sit right on a
/// 375pt iPhone SE / mini and a 440pt Pro Max alike (泉 2026-12-04:
/// 做好 iPhone 各版本 UI 适配).
enum LayoutMetrics {
    /// Guide order-rail width: slimmer on narrow phones so the
    /// species pane keeps room for names.
    static func railWidth(forWidth w: CGFloat) -> CGFloat {
        w < 390 ? 92 : 106
    }
}

struct CutoutView: View {
    let urlString: String?
    var height: CGFloat = 64
    @State private var failed = false
    @State private var attempt = 0

    var body: some View {
        ZStack {
            if let urlString, let url = URL(string: urlString) {
                KFImage(url)
                    .placeholder { BirdPlaceholder(seed: urlString, ratio: 0.70) }
                    .setProcessor(DownsamplingImageProcessor(
                        size: CGSize(width: height * 2, height: height)))
                    .onFailure { _ in failed = true }
                    .onSuccess { _ in failed = false }
                    .fade(duration: 0.3)
                    .resizable()
                    .scaledToFit()
                    .id(attempt)
                if failed {
                    VStack {
                        Spacer()
                        HStack {
                            Spacer()
                            Button("重试") {
                                failed = false
                                attempt += 1
                            }
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(Color.mossDeep)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 3.5)
                            .background(Capsule().fill(Color.white.opacity(0.88)))
                            .padding(8)
                        }
                    }
                }
            } else {
                BirdPlaceholder(seed: urlString ?? "none", ratio: 0.70)
            }
        }
        .frame(height: height)
    }
}

/// Animated equalizer bars (mock `.eq`): alternating teal / amber,
/// driven by a timeline so every surface animates in sync.
struct EQBars: View {
    var barCount: Int = 5
    var height: CGFloat = 20
    var playing: Bool = true
    var colors: [Color] = [Color.moss, Color.ochre]

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !playing)) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            HStack(alignment: .bottom, spacing: 3) {
                ForEach(0..<barCount, id: \.self) { i in
                    let phase = playing
                        ? 0.35 + 0.65 * abs(sin(t * 3.1 + Double(i) * 0.9))
                        : 0.35
                    RoundedRectangle(cornerRadius: 2)
                        .fill(colors[i % colors.count])
                        .frame(width: 4, height: height * phase)
                }
            }
            .frame(height: height, alignment: .bottom)
        }
    }
}

/// Deterministic pseudo-waveform (seeded by a string) — a decorative stand-in
/// until real spectrograms ship; progress tints the played fraction amber.
/// With `animating` the bars run a FRAME animation like the bouncing
/// music-note equalizers （泉 2026-11-21): heights snap between the
/// discrete `levels`, one frame every 200ms, instead of morphing
/// smoothly. Native drawing, not an animated image — neither
/// platform renders animated SVG natively.
struct WaveformView: View {
    let seed: String
    var progress: Double = 0
    var barCount: Int = 48
    var tinted: Color = .ochre
    var base: Color = Color.white.opacity(0.28)
    var animating: Bool = false
    /// While animating, played bars fill with a 青碧 → 晨光琥珀
    /// gradient whose phase flows along the strip (one full cycle
    /// per 20 frames = 4 s, stepped with the same 200 ms frame
    /// rhythm as the bar heights). At rest the strip is unchanged.
    var flowingGradient: Bool = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Discrete bar-height levels of the frame loop.
    static let levels: [Double] = [1.0, 0.55, 0.8, 0.35, 0.65, 0.45]

    var body: some View {
        if animating && !reduceMotion {
            TimelineView(.periodic(from: .now, by: 0.2)) { ctx in
                barsView(frame: Int(ctx.date.timeIntervalSinceReferenceDate / 0.2),
                         flowing: flowingGradient)
            }
        } else {
            barsView(frame: 0, flowing: false)
        }
    }

    private func barsView(frame: Int, flowing: Bool) -> some View {
        GeometryReader { geo in
            let bars = Self.bars(seed: seed, count: barCount)
            HStack(alignment: .center, spacing: 2) {
                ForEach(Array(bars.enumerated()), id: \.offset) { i, h in
                    // At rest the bars show the animation's initial
                    // frame (frame 0), so pressing play never makes
                    // the strip jump （泉 2026-11-21).
                    let level = Self.levels[(frame + i) % Self.levels.count]
                    let played = Double(i) / Double(max(barCount, 1)) <= progress
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(flowing && played
                              ? AnyShapeStyle(gradientBar(index: i, frame: frame))
                              : AnyShapeStyle(played ? tinted : base))
                        .frame(width: max(2, (geo.size.width - CGFloat(barCount) * 2) / CGFloat(barCount)),
                               height: max(3, h * level * geo.size.height))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    /// Gradient slice for one bar: the bar shows the colour at its
    /// position along a moss → amber → moss cycle, offset by the
    /// frame phase so the colour flows along the strip while
    /// playing. The gradient span is stretched to the full strip
    /// width (in bar units) so each bar reads as one slice.
    private func gradientBar(index: Int, frame: Int) -> LinearGradient {
        let position = Double(index) / Double(max(barCount, 1))
        let phase = Double(frame % 20) / 20.0
        var fraction = position + phase
        fraction -= floor(fraction)
        let span = Double(max(barCount, 1))
        let startX = 0.5 - fraction * span
        return LinearGradient(
            stops: [
                .init(color: Color.moss, location: 0),
                .init(color: Color.priBright, location: 0.35),
                .init(color: Color.ochre, location: 0.65),
                .init(color: Color.moss, location: 1),
            ],
            startPoint: UnitPoint(x: startX, y: 0.5),
            endPoint: UnitPoint(x: startX + span, y: 0.5))
    }

    static func bars(seed: String, count: Int) -> [Double] {
        var state: UInt64 = 0xcbf29ce484222325
        for b in seed.utf8 { state = (state ^ UInt64(b)) &* 0x100000001b3 }
        var out: [Double] = []
        for _ in 0..<count {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            let v = Double((state >> 33) % 1000) / 1000.0
            out.append(0.25 + 0.75 * v)
        }
        return out
    }
}

/// Glass card surface (mock: white 68% + blur + 1.5px white rim +
/// teal-tinted soft shadow). Blur is approximated by the translucent
/// fill over the mint stage gradient.
struct GlassCard: ViewModifier {
    var radius: CGFloat = 20

    func body(content: Content) -> some View {
        content
            .background(Color.glassFill, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(Color.glassBorder, lineWidth: 1.5)
            )
            .shadow(color: Color.glassShadow, radius: 15, x: 0, y: 5)
    }
}

extension View {
    func glassCard(radius: CGFloat = 20) -> some View {
        modifier(GlassCard(radius: radius))
    }

    /// Mint stage gradient for full screens.
    func paperBackground() -> some View {
        background(
            LinearGradient(colors: [Color.paperTop, Color.paperBottom],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
        )
    }
}
