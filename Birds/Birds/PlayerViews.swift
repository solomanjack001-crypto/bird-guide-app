import Kingfisher
import SwiftUI

func formatTime(_ seconds: Double) -> String {
    guard seconds.isFinite, seconds >= 0 else { return "0:00" }
    let s = Int(seconds.rounded())
    return String(format: "%d:%02d", s / 60, s % 60)
}

/// Full-screen player （晨雾青谷， 方案 A), presented as a sheet from
/// the root: hero glass card with the cutout + tags + EQ bars, a
/// sonogram panel with an amber scan line at the playhead, gradient
/// main control, and always-visible license meta.
struct PlayerView: View {
    @EnvironmentObject var audio: AudioPlayer
    @EnvironmentObject var favorites: FavoritesStore
    @Environment(\.dismiss) private var dismiss

    private var progress: Double {
        audio.duration > 0 ? audio.currentTime / audio.duration : 0
    }

    var body: some View {
        Group {
            if let np = audio.nowPlaying {
                ScrollView {
                    VStack(spacing: 0) {
                        Capsule()
                            .fill(Color.inkSub.opacity(0.4))
                            .frame(width: 36, height: 5)
                            .padding(.top, 8)

                        // Header (mock `.a-h1`)
                        VStack(alignment: .leading, spacing: 0) {
                            Text("正在播放")
                                .font(.system(size: 12, weight: .semibold))
                                .tracking(1)
                                .foregroundStyle(Color.moss)
                            Text(np.title)
                                .font(.system(size: 28, weight: .bold))
                                .foregroundStyle(Color.ink)
                                .padding(.top, 3)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 14)

                        hero(np)
                            .padding(.top, 20)
                        sonoPanel(np)
                            .padding(.top, 16)
                        timeRow
                        controls
                        meta(np)
                            .padding(.top, 20)
                    }
                    .padding(.horizontal, 24)
                    .padding(.bottom, 24)
                }
            } else {
                VStack(spacing: 12) {
                    Image(systemName: "waveform")
                        .font(.system(size: 44))
                        .foregroundStyle(Color.inkSub)
                    Text("暂无正在播放的录音")
                        .foregroundStyle(Color.inkSub)
                    Button("关闭") { dismiss() }
                }
                .padding()
            }
        }
        .paperBackground()
        .presentationDetents([.large])
    }

    // MARK: - Hero card

    private func hero(_ np: NowPlaying) -> some View {
        VStack(spacing: 0) {
            CutoutView(urlString: np.stickerURL, height: 132)
            HStack(spacing: 8) {
                if !np.subtitle.isEmpty {
                    tagPill(np.subtitle, fill: Color.mossTint, fg: Color.mossDeep)
                }
                if audio.duration > 0 {
                    tagPill(formatTime(audio.duration), fill: Color.mossTint, fg: Color.mossDeep)
                }
            }
            .padding(.top, 8)
            EQBars(barCount: 5, height: 22, playing: audio.isPlaying)
                .padding(.top, 12)
        }
        .padding(.vertical, 22)
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity)
        .glassCard(radius: 30)
    }

    private func tagPill(_ text: String, fill: Color, fg: Color) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(fg)
            .padding(.horizontal, 12)
            .padding(.vertical, 4)
            .background(fill, in: Capsule())
    }

    // MARK: - Sonogram panel

    private func sonoPanel(_ np: NowPlaying) -> some View {
        GeometryReader { geo in
            ZStack {
                // The dark well backs the sonogram image only; the
                // frame animation gets NO background （泉 2026-11-21)
                // — just green bouncing bars on the player surface.
                if np.sonoURL != nil {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.playerWell)
                }
                WaveformView(seed: np.url, progress: progress, barCount: 56,
                             tinted: np.sonoURL == nil ? Color.moss : Color.ochre,
                             base: np.sonoURL == nil
                                 ? Color(hex: 0x74C69D).opacity(0.35)
                                 : Color.white.opacity(0.28),
                             animating: audio.isPlaying)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 18)
                if let sono = np.sonoURL, let url = URL(string: sono) {
                    KFImage(url)
                        .setProcessor(DownsamplingImageProcessor(
                            size: CGSize(width: 800, height: 300)))
                        .resizable()
                        .scaledToFill()
                        .colorInvert()
                        .opacity(0.88)
                }
                // Played fraction wash + amber scan line (mock `.p-prog`).
                HStack(spacing: 0) {
                    Rectangle()
                        .fill(Color(hex: 0x12B3A1).opacity(0.30))
                        .frame(width: geo.size.width * progress)
                    Rectangle()
                        .fill(Color.ochre)
                        .frame(width: 2.5)
                    Spacer(minLength: 0)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onEnded { v in
                        audio.seek(toFraction: Double(v.location.x / max(geo.size.width, 1)))
                    }
            )
        }
        .frame(height: 110)
    }

    private var timeRow: some View {
        HStack {
            Text(formatTime(audio.currentTime))
            Spacer()
            Text(formatTime(audio.duration))
        }
        .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
        .foregroundStyle(Color.inkSub)
        .padding(.horizontal, 4)
        .padding(.top, 10)
        .accessibilityLabel(String(localized: "第 \(Int(audio.currentTime)) 秒，共 \(Int(audio.duration)) 秒"))
    }

    // MARK: - Controls

    private var controls: some View {
        HStack(spacing: 26) {
            Button {
                audio.skip(by: -5)
            } label: {
                Image(systemName: "gobackward.5")
                    .font(.system(size: 17))
                    .foregroundStyle(Color.mossDeep)
                    .frame(width: 44, height: 44)
                    .background(Color.glassFill, in: Circle())
                    .overlay(Circle().strokeBorder(Color.glassBorder, lineWidth: 1.5))
            }
            Button {
                audio.togglePlayPause()
            } label: {
                Image(systemName: audio.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 22))
                    .foregroundStyle(.white)
                    .frame(width: 66, height: 66)
                    .background(LinearGradient.cta, in: Circle())
                    .shadow(color: Color.moss.opacity(0.4), radius: 11, y: 5)
            }
            Button {
                audio.skip(by: 5)
            } label: {
                Image(systemName: "goforward.5")
                    .font(.system(size: 17))
                    .foregroundStyle(Color.mossDeep)
                    .frame(width: 44, height: 44)
                    .background(Color.glassFill, in: Circle())
                    .overlay(Circle().strokeBorder(Color.glassBorder, lineWidth: 1.5))
            }
        }
        .buttonStyle(.plain)
        .padding(.top, 18)
    }

    // MARK: - Meta

    private func meta(_ np: NowPlaying) -> some View {
        VStack(spacing: 12) {
            if audio.loadFailed {
                Button {
                    if let np = audio.nowPlaying { audio.play(np) }
                } label: {
                    Label("加载失败，点此重试", systemImage: "arrow.clockwise")
                        .font(.subheadline)
                        .foregroundStyle(Color.danger)
                }
            }
            if let line = np.licenseLine {
                Text(line)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color.inkSub)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.glassFill, in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.moss.opacity(0.18), lineWidth: 1))
            }
            HStack(spacing: 8) {
                Button {
                    audio.loop.toggle()
                } label: {
                    Label("循环播放", systemImage: "repeat")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(audio.loop ? Color.mossDeep : Color.inkSub)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(audio.loop ? Color.mossTint : Color.glassFill, in: Capsule())
                }
                .buttonStyle(.plain)
                if let sid = np.speciesId {
                    Button {
                        favorites.toggle(sid)
                    } label: {
                        Label(LocalizedStringKey(favorites.contains(sid) ? "已收藏" : "收藏这个物种"),
                              systemImage: favorites.contains(sid) ? "heart.fill" : "heart")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(favorites.contains(sid) ? Color.heart : Color.inkSub)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Color.glassFill, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
