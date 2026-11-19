import SwiftUI

/// First-launch onboarding laid over the datapack download
/// (docs/onboarding-and-rating.md, approved by 泉 2026-11-19).
/// Shown only while `hasSeenOnboarding` is false. The download runs
/// underneath (DataPackManager lives in the App object); every page
/// keeps the same progress strip at the bottom, and the final CTA
/// 「进入图鉴」 lights up only when the pack is ready. Visuals follow
/// 晨雾青谷 (the doc's 田野手账 palette note predates the redesign).
/// Page 3 copy was adjusted when the 播放 tab was removed: it no
/// longer mentions a playlist tab.
struct OnboardingView: View {
    @EnvironmentObject var pack: DataPackManager
    let onDone: () -> Void
    @State private var page = 0

    /// The hero sticker loads straight from the sticker CDN: the
    /// datapack (and with it the local sticker index) does not exist
    /// yet on first launch.
    private let heroURL = "https://cdn.jsdelivr.net/gh/alchaincyf/huashu-bird-sticker@main/stickers/Coraciiformes/Alcedinidae/Alcedo_atthis.webp"

    private struct Page {
        let symbol: String
        let title: String
        let sub: String
    }

    private let pages: [Page] = [
        Page(symbol: "ear",
             title: "11,011 种鸟，\n9,972 种能听见叫声",
             sub: "数万条精选录音，来自全球观鸟者实地录制。"),
        Page(symbol: "person.wave.2",
             title: "从叫声认出它是谁",
             sub: "猜叫声小游戏，听一段、猜一种，耳朵越练越灵。"),
        Page(symbol: "books.vertical",
             title: "图鉴、每日一鸟，都在这",
             sub: "数据包一次下载，之后离线也能翻。"),
    ]

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: 0xD8F0E8), Color(hex: 0xEAF8F2), Color(hex: 0xFFF2DB)],
                startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()
            Circle()
                .fill(Color.moss.opacity(0.18))
                .frame(width: 300, height: 300)
                .blur(radius: 50)
                .offset(x: -140, y: -320)
            Circle()
                .fill(Color.ochre.opacity(0.18))
                .frame(width: 220, height: 220)
                .blur(radius: 50)
                .offset(x: 150, y: 300)

            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    Button("跳过") { onDone() }
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color.mossDeep)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)

                CutoutView(urlString: heroURL, height: 150)
                    .padding(.top, 10)
                    .offset(x: CGFloat(page - 1) * 10)
                    .animation(.easeInOut(duration: 0.45), value: page)
                    .shadow(color: Color.mossDeep.opacity(0.22), radius: 14, y: 8)

                TabView(selection: $page) {
                    ForEach(Array(pages.enumerated()), id: \.offset) { i, p in
                        VStack(spacing: 0) {
                            Image(systemName: p.symbol)
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(Color.mossDeep)
                                .frame(width: 34, height: 34)
                                .background(Color.mossTint, in: Circle())
                            Text(p.title)
                                .font(.system(size: 27, weight: .heavy))
                                .foregroundStyle(Color.ink)
                                .multilineTextAlignment(.center)
                                .lineSpacing(5)
                                .padding(.top, 16)
                            Text(p.sub)
                                .font(.system(size: 14))
                                .foregroundStyle(Color.inkSub)
                                .multilineTextAlignment(.center)
                                .padding(.top, 10)
                                .padding(.horizontal, 40)
                        }
                        .tag(i)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .frame(height: 240)

                // Page dots
                HStack(spacing: 7) {
                    ForEach(pages.indices, id: \.self) { i in
                        Capsule()
                            .fill(i == page ? Color.moss : Color.moss.opacity(0.25))
                            .frame(width: i == page ? 20 : 7, height: 7)
                            .animation(.easeInOut(duration: 0.25), value: page)
                    }
                }

                Spacer(minLength: 12)

                // Download progress strip — same on every page.
                Group {
                    switch pack.phase {
                    case .checking:
                        Label("正在检查数据包…", systemImage: "arrow.down.circle")
                    case .downloading:
                        Label("正在下载鸟类数据包（约 19MB）…", systemImage: "arrow.down.circle")
                    case .unpacking:
                        Label("正在解压数据包…", systemImage: "arrow.down.circle")
                    case .failed(let message):
                        Label(message, systemImage: "exclamationmark.triangle")
                    case .ready:
                        Label("数据包已就绪", systemImage: "checkmark.circle")
                    }
                }
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(Color.inkSub)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)

                if case .failed(_) = pack.phase {
                    Button("重试") { Task { await pack.bootstrap() } }
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Color.mossDeep)
                        .padding(.top, 6)
                }

                ctaButton
                    .padding(.top, 14)
                    .padding(.horizontal, 24)
                    .padding(.bottom, 28)
            }
        }
    }

    @ViewBuilder
    private var ctaButton: some View {
        if page < pages.count - 1 {
            Button {
                withAnimation { page += 1 }
            } label: {
                Text("下一页")
                    .font(.system(size: 15.5, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(LinearGradient.cta, in: Capsule())
                    .shadow(color: Color.moss.opacity(0.4), radius: 12, y: 5)
            }
            .buttonStyle(.plain)
        } else if pack.phase == .ready {
            Button {
                onDone()
            } label: {
                Text("进入图鉴")
                    .font(.system(size: 15.5, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(LinearGradient.cta, in: Capsule())
                    .shadow(color: Color.moss.opacity(0.4), radius: 12, y: 5)
            }
            .buttonStyle(.plain)
        } else {
            Text("数据包下载中…")
                .font(.system(size: 15.5, weight: .bold))
                .foregroundStyle(Color.inkSub)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 15)
                .background(Color.glassFill, in: Capsule())
                .overlay(Capsule().strokeBorder(Color.glassBorder, lineWidth: 1.5))
        }
    }
}
