import SwiftUI

/// First-launch onboarding laid over the datapack bootstrap
/// (docs/onboarding-and-rating.md, approved by 泉 2026-11-19).
/// Shown only while `hasSeenOnboarding` is false.
///
/// Page 0 is the welcome cover: since 2026-11-20 evening （泉） it
/// mirrors the launch screen's 主推 static composition (cutout
/// kingfisher, ALCEDO wordmark, subtitle, amber bar, footer line);
/// its 开始探索 enters the app directly, swiping continues to the
/// three feature pages. The
/// feature pages keep the pack progress strip at the bottom, and
/// their final CTA 「进入图鉴」 lights up only when the pack is ready.
/// (The separate light WelcomeView step was folded into this cover.)
struct OnboardingView: View {
    @EnvironmentObject var pack: DataPackManager
    let onDone: () -> Void
    @State private var page = 0

    /// The feature-page hero is the 普通翠鸟 (Alcedo atthis) sticker
    /// BUNDLED in the asset catalog (OnboardHero) — 泉 2026-11-20:
    /// onboarding must not wait on network images; the datapack (and
    /// with it the sticker index) does not exist yet on first launch.

    private struct Page {
        let symbol: String
        let title: LocalizedStringKey
        let sub: LocalizedStringKey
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

    private var pageCount: Int { pages.count + 1 }
    private var onCover: Bool { page == 0 }

    var body: some View {
        ZStack {
            TabView(selection: $page) {
                coverPage.tag(0)
                ForEach(Array(pages.enumerated()), id: \.offset) { i, p in
                    featurePage(p).tag(i + 1)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    Button("跳过") { onDone() }
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(onCover ? .white : Color.mossDeep)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(onCover ? Color.white.opacity(0.16) : Color.clear, in: Capsule())
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)

                Spacer()

                // Page dots
                HStack(spacing: 7) {
                    ForEach(0..<pageCount, id: \.self) { i in
                        Capsule()
                            .fill(dotColor(i))
                            .frame(width: i == page ? 20 : 7, height: 7)
                            .animation(.easeInOut(duration: 0.25), value: page)
                    }
                }
                .padding(.bottom, 16)

                if onCover {
                    Button {
                        onDone()
                    } label: {
                        Text("开始探索")
                            .font(.system(size: 15.5, weight: .bold))
                            .foregroundStyle(Color.ink)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 15)
                            .background(LinearGradient.amberCTA, in: Capsule())
                            .shadow(color: Color.ochre.opacity(0.45), radius: 14, y: 6)
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 24)
                    .padding(.bottom, 30)
                } else {
                    // Download progress strip — same on every feature page.
                    Group {
                        switch pack.phase {
                        case .checking:
                            Label("正在检查数据包…", systemImage: "arrow.down.circle")
                        case .downloading:
                            Label("正在下载鸟类数据包…", systemImage: "arrow.down.circle")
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
    }

    private func dotColor(_ i: Int) -> Color {
        if onCover {
            return i == page ? Color.ochre : Color.white.opacity(0.3)
        }
        return i == page ? Color.moss : Color.moss.opacity(0.25)
    }

    // MARK: - Welcome cover (page 0, 主推 static, same as launch)

    private var coverPage: some View {
        ZStack {
            LinearGradient.skyDeep.ignoresSafeArea()
            WelcomeCoverContent()
        }
    }

    // MARK: - Feature pages (light)

    private func featurePage(_ p: Page) -> some View {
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
                Spacer()
                Image("OnboardHero")
                    .resizable()
                    .scaledToFit()
                    .frame(height: 150)
                    .shadow(color: Color.mossDeep.opacity(0.22), radius: 14, y: 8)
                Image(systemName: p.symbol)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Color.mossDeep)
                    .frame(width: 34, height: 34)
                    .background(Color.mossTint, in: Circle())
                    .padding(.top, 26)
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
                Spacer()
                Spacer()
            }
        }
    }

    @ViewBuilder
    private var ctaButton: some View {
        if page < pageCount - 1 {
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

/// The welcome cover content — since 2026-11-20 evening （泉） the
/// cover uses the SAME 主推 static composition as the launch screen:
/// cutout kingfisher centered high, ALCEDO wordmark, subtitle,
/// amber bar, localized footer line. The wordmark lines are brand
/// text (never localized); the footer goes through the catalog.
private struct WelcomeCoverContent: View {
    @State private var appeared = false

    var body: some View {
        VStack(spacing: 0) {
            Spacer()

            Image("LaunchBird")
                .resizable()
                .scaledToFit()
                .frame(width: 272)
                .shadow(color: Color.black.opacity(0.25), radius: 18, y: 10)

            Text("ALCEDO")
                .font(.system(size: 34, weight: .bold))
                .tracking(7)
                .foregroundStyle(.white)
                .padding(.top, 26)

            Text("BIRD SOUND ID & FIELD GUIDE")
                .font(.system(size: 11))
                .tracking(2.2)
                .foregroundStyle(.white.opacity(0.55))
                .padding(.top, 7)

            RoundedRectangle(cornerRadius: 2)
                .fill(Color.ochre)
                .frame(width: 36, height: 4)
                .padding(.top, 14)

            Text("共 11,011 种鸟在等你")
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.5))
                .padding(.top, 14)

            Spacer()
            Spacer()
        }
        .padding(.horizontal, 28)
        .opacity(appeared ? 1 : 0)
        .animation(.easeOut(duration: 0.6), value: appeared)
        .onAppear { appeared = true }
    }
}
