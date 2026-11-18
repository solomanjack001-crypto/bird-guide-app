import SwiftUI
import UIKit

/// 「田野手账」design tokens (prototype/01-视觉设计方向.md).
/// All colors are dynamic (light/dark) so views never branch on color scheme.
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
        Color(UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(
                red: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255,
                alpha: 1
            )
        })
    }

    // Brand
    static let moss = dyn(0x2D6A4F, 0x74C69D)          // 苔林绿 primary
    static let mossDeep = dyn(0x1B4332, 0x40916C)      // pressed / deep green
    static let mossTint = dyn(0xD8F3DC, 0x1E3A2F)      // pale green fill (--primary-soft)
    static let ochre = dyn(0xE76F51, 0xF4A261)         // 赭橙 secondary (sound)
    // Paper neutrals
    static let paper = dyn(0xFAF7F2, 0x141614)          // app background
    static let card = dyn(0xFFFFFF, 0x1E221E)           // card surface
    static let ink = dyn(0x1C1B18, 0xF2F0EB)            // primary text
    static let inkSub = dyn(0x6B6862, 0x9A9C97)         // secondary text
    static let hairline = dyn(0xE8E3DA, 0x2C312C)       // separators / sticker rim
    static let searchFill = dyn(0xEFEAE1, 0x262B26)     // search field fill
    static let stickerBack = dyn(0xFFFFFF, 0x2A2F2A)    // sticker container
    // Semantic
    static let warn = dyn(0xE9A23B, 0xF4C453)
    static let danger = dyn(0xD64545, 0xF07070)
    /// Player / waveform well: deep ink in both modes (spec: 双模式不变).
    static let playerWell = Color(hex: 0x141614)

    /// IUCN badge color, fixed semantics across color schemes.
    static func iucn(_ code: String?) -> Color {
        switch (code ?? "").uppercased() {
        case "LC": return Color(hex: 0x8FBC8F)
        case "NT": return Color(hex: 0xE9C46A)
        case "VU": return Color(hex: 0xF4A261)
        case "EN": return Color(hex: 0xE76F51)
        case "CR": return Color(hex: 0xD64545)
        case "EW", "EX": return Color(hex: 0x5C5A55)
        default: return Color(hex: 0x9A9C97)
        }
    }

    /// Recording quality badge: A green → E gray.
    static func quality(_ q: String?) -> Color {
        switch (q ?? "").uppercased() {
        case "A": return dyn(0x40916C, 0x74C69D)
        case "B": return dyn(0x74A57F, 0x8FBC8F)
        case "C": return dyn(0xE9A23B, 0xF4C453)
        case "D": return dyn(0xE76F51, 0xF4A261)
        default: return dyn(0x9A9C97, 0x6B6862)
        }
    }
}

/// IUCN badge label with Chinese status: 「LC 无危」.
func iucnLabel(_ code: String?) -> String {
    switch (code ?? "").uppercased() {
    case "LC": return "LC 无危"
    case "NT": return "NT 近危"
    case "VU": return "VU 易危"
    case "EN": return "EN 濒危"
    case "CR": return "CR 极危"
    case "EW": return "EW 野外灭绝"
    case "EX": return "EX 灭绝"
    default: return code ?? ""
    }
}

/// Small capsule badge (11pt medium, spec §二/§六.7).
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
struct StickerView: View {
    let urlString: String?
    var size: CGFloat = 56

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(Color.stickerBack)
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .strokeBorder(Color.hairline, lineWidth: 1)
            if let urlString, let url = URL(string: urlString) {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let img):
                        img.resizable().scaledToFit().padding(size * 0.08)
                    default:
                        placeholder
                    }
                }
            } else {
                placeholder
            }
        }
        .frame(width: size, height: size)
    }

    private var placeholder: some View {
        Image(systemName: "bird")
            .font(.system(size: size * 0.4))
            .foregroundStyle(Color.inkSub)
    }
}

/// Deterministic pseudo-waveform (seeded by a string) — a decorative stand-in
/// until real spectrograms ship; progress tints the played fraction ochre.
struct WaveformView: View {
    let seed: String
    var progress: Double = 0
    var barCount: Int = 48
    var tinted: Color = .ochre
    var base: Color = Color.white.opacity(0.28)

    var body: some View {
        GeometryReader { geo in
            let bars = Self.bars(seed: seed, count: barCount)
            HStack(alignment: .center, spacing: 2) {
                ForEach(Array(bars.enumerated()), id: \.offset) { i, h in
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(Double(i) / Double(max(barCount, 1)) <= progress ? tinted : base)
                        .frame(width: max(2, (geo.size.width - CGFloat(barCount) * 2) / CGFloat(barCount)),
                               height: max(3, h * geo.size.height))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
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

extension View {
    /// Paper background for full screens.
    func paperBackground() -> some View {
        background(Color.paper.ignoresSafeArea())
    }
}
