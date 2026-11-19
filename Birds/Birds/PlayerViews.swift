import SwiftUI

func formatTime(_ seconds: Double) -> String {
    guard seconds.isFinite, seconds >= 0 else { return "0:00" }
    let s = Int(seconds.rounded())
    return String(format: "%d:%02d", s / 60, s % 60)
}

/// Full-screen player (spec 02 §3.5), presented as a sheet from the root.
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
                VStack(spacing: 20) {
                    Capsule()
                        .fill(Color.inkSub.opacity(0.4))
                        .frame(width: 36, height: 5)
                        .padding(.top, 8)

                    // Species header
                    VStack(spacing: 8) {
                        StickerView(urlString: np.stickerURL, size: 112)
                        Text(np.title)
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(Color.ink)
                        if !np.subtitle.isEmpty {
                            Text(np.subtitle)
                                .font(.subheadline)
                                .foregroundStyle(Color.inkSub)
                        }
                    }

                    // Waveform well: tap / drag to seek
                    GeometryReader { geo in
                        ZStack {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(Color.playerWell)
                            WaveformView(seed: np.url, progress: progress, barCount: 56)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 18)
                        }
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .onEnded { v in
                                    audio.seek(toFraction: Double(v.location.x / max(geo.size.width, 1)))
                                }
                        )
                    }
                    .frame(height: 160)

                    HStack {
                        Text(formatTime(audio.currentTime)).font(.callout.monospacedDigit())
                        Spacer()
                        Text(formatTime(audio.duration)).font(.callout.monospacedDigit())
                    }
                    .foregroundStyle(Color.inkSub)
                    .accessibilityLabel("第 \(Int(audio.currentTime)) 秒，共 \(Int(audio.duration)) 秒")

                    // Controls
                    HStack(spacing: 28) {
                        Button {
                            audio.skip(by: -5)
                        } label: {
                            Image(systemName: "gobackward.5")
                                .font(.system(size: 24))
                                .foregroundStyle(Color.ink)
                                .frame(width: 44, height: 44)
                        }
                        Button {
                            audio.togglePlayPause()
                        } label: {
                            Image(systemName: audio.isPlaying ? "pause.fill" : "play.fill")
                                .font(.system(size: 26))
                                .foregroundStyle(.white)
                                .frame(width: 64, height: 64)
                                .background(Color.moss, in: Circle())
                        }
                        Button {
                            audio.skip(by: 5)
                        } label: {
                            Image(systemName: "goforward.5")
                                .font(.system(size: 24))
                                .foregroundStyle(Color.ink)
                                .frame(width: 44, height: 44)
                        }
                        Button {
                            audio.loop.toggle()
                        } label: {
                            Image(systemName: "repeat")
                                .font(.system(size: 20))
                                .foregroundStyle(audio.loop ? Color.ochre : Color.inkSub)
                                .frame(width: 44, height: 44)
                        }
                    }

                    if audio.loadFailed {
                        Button {
                            if let np = audio.nowPlaying { audio.play(np) }
                        } label: {
                            Label("加载失败，点此重试", systemImage: "arrow.clockwise")
                                .font(.subheadline)
                                .foregroundStyle(Color.danger)
                        }
                    }

                    // Meta / license (always visible, spec §5.3)
                    VStack(spacing: 6) {
                        if let line = np.licenseLine {
                            Text(line)
                                .font(.caption)
                                .foregroundStyle(Color.inkSub)
                                .multilineTextAlignment(.center)
                        }
                        if let sid = np.speciesId {
                            Button {
                                favorites.toggle(sid)
                            } label: {
                                Label(favorites.contains(sid) ? "已收藏" : "收藏这个物种",
                                      systemImage: favorites.contains(sid) ? "heart.fill" : "heart")
                                    .font(.subheadline)
                                    .foregroundStyle(favorites.contains(sid) ? Color.ochre : Color.moss)
                            }
                        }
                    }

                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 20)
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
}
