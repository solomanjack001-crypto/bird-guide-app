import SwiftUI

/// First-launch welcome （晨雾青谷 方案 A, absorbing 方案 B's opening):
/// sky gradient stage, floating kingfisher cutout, gradient headline,
/// three glass stat chips with truthful counts, gradient CTA.
struct WelcomeView: View {
    let db: BirdDatabase
    let onStart: () -> Void

    var body: some View {
        ZStack {
            // Sky gradient + soft color blobs (mock `.w-page`).
            LinearGradient(
                colors: [Color(hex: 0xD8F0E8), Color(hex: 0xEAF8F2), Color(hex: 0xFFF2DB)],
                startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()
            Circle()
                .fill(Color.moss.opacity(0.20))
                .frame(width: 320, height: 320)
                .blur(radius: 50)
                .offset(x: -140, y: -320)
            Circle()
                .fill(Color.ochre.opacity(0.20))
                .frame(width: 240, height: 240)
                .blur(radius: 50)
                .offset(x: 140, y: 330)

            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    Button("跳过") { onStart() }
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 7)
                        .background(Color.moss.opacity(0.5), in: Capsule())
                }
                .padding(.horizontal, 24)
                .padding(.top, 12)

                // Flock silhouettes (simple SF-free path art via text glyphs is
                // fragile; use three small bird symbols instead).
                HStack(spacing: 46) {
                    Image(systemName: "bird")
                        .font(.system(size: 15))
                    Image(systemName: "bird")
                        .font(.system(size: 11))
                        .padding(.top, 16)
                    Image(systemName: "bird")
                        .font(.system(size: 13))
                }
                .foregroundStyle(Color.mossDeep.opacity(0.55))
                .padding(.top, 26)

                CutoutView(urlString: db.summary(for: "Alcedo_atthis")?.stickerURL, height: 168)
                    .padding(.top, 18)
                    .shadow(color: Color.mossDeep.opacity(0.24), radius: 16, y: 10)

                Text("每一种鸟鸣，\n都值得被听见")
                    .font(.system(size: 32, weight: .heavy))
                    .lineSpacing(6)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(
                        LinearGradient(colors: [Color(hex: 0x0B8C7D), Color(hex: 0x22B98C), Color(hex: 0xF59E1B)],
                                       startPoint: .leading, endPoint: .trailing)
                    )
                    .padding(.top, 34)
                    .padding(.horizontal, 32)

                HStack(spacing: 8) {
                    statChip("11,011", "鸟种图鉴", color: Color.mossDeep)
                    statChip("98 万+", "真实录音", color: Color(hex: 0x22B98C))
                    statChip("11,011", "张鸟类贴纸", color: Color(hex: 0xF59E1B))
                }
                .padding(.horizontal, 24)
                .padding(.top, 30)

                Button {
                    onStart()
                } label: {
                    Text("开始探索")
                        .font(.system(size: 15.5, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 54)
                        .padding(.vertical, 15)
                        .background(LinearGradient.cta, in: Capsule())
                        .shadow(color: Color.moss.opacity(0.4), radius: 12, y: 5)
                }
                .buttonStyle(.plain)
                .padding(.top, 38)

                Spacer()
            }
        }
    }

    private func statChip(_ value: LocalizedStringKey, _ label: LocalizedStringKey, color: Color) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(color)
            Text(label)
                .font(.system(size: 10.5))
                .foregroundStyle(Color.inkSub)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .glassCard(radius: 16)
    }
}
