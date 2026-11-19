import SwiftUI

/// Tab 3 播放： now-playing card (or empty state) + 快速播放 list
/// (each featured species' best recording, prototype v2 layout).
struct PlayTabView: View {
    let db: BirdDatabase
    @EnvironmentObject var audio: AudioPlayer
    @State private var featured: [SpeciesSummary] = []

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("随时听")
                            .font(.system(size: 12, weight: .semibold))
                            .tracking(1)
                            .foregroundStyle(Color.moss)
                            .padding(.top, 14)
                        Text("播放")
                            .font(.system(size: 28, weight: .bold))
                            .foregroundStyle(Color.ink)
                            .padding(.top, 3)
                    }
                    nowSection
                    quickPlay
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
            .paperBackground()
            .toolbar(.hidden, for: .navigationBar)
            .onAppear { featured = db.featuredSpecies() }
        }
    }

    private var nowSection: some View {
        Group {
            if let np = audio.nowPlaying {
                Button {
                    NotificationCenter.default.post(name: .openFullPlayer, object: nil)
                } label: {
                    HStack(spacing: 12) {
                        StickerView(urlString: np.stickerURL, size: 56)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("正在播放")
                                .font(.caption)
                                .foregroundStyle(Color.ochre)
                            Text(np.title)
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(Color.ink)
                                .lineLimit(1)
                            Text(np.subtitle)
                                .font(.caption)
                                .foregroundStyle(Color.inkSub)
                                .lineLimit(1)
                        }
                        Spacer()
                        WaveformView(seed: np.url,
                                     progress: audio.duration > 0 ? audio.currentTime / audio.duration : 0,
                                     barCount: 16, tinted: Color.ochre, base: Color.inkSub.opacity(0.3))
                            .frame(width: 52, height: 24)
                    }
                    .padding(12)
                    .glassCard(radius: 20)
                }
                .buttonStyle(.plain)
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "headphones")
                        .font(.system(size: 30))
                        .foregroundStyle(Color.inkSub)
                        .frame(width: 76, height: 76)
                        .background(Color.searchFill, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    Text("还没有在播放")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Color.ink)
                    Text("从发现页随机听一鸟，或在详情页播放录音")
                        .font(.caption)
                        .foregroundStyle(Color.inkSub)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
                .glassCard(radius: 20)
            }
        }
    }

    private var quickPlay: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                SectionTitle(text: "快速播放")
                Spacer()
                Text("每物种质量最高一条")
                    .font(.caption)
                    .foregroundStyle(Color.inkSub)
            }
            LazyVStack(spacing: 8) {
                ForEach(featured) { sp in
                    QuickPlayRow(species: sp, db: db)
                }
            }
        }
    }
}

/// One quick-play row: sticker, name, 「XC… · 类型 · 时长」, pale-green
/// circular play button; tapping the row opens the species page.
struct QuickPlayRow: View {
    let species: SpeciesSummary
    let db: BirdDatabase
    @EnvironmentObject var audio: AudioPlayer
    @State private var call: BirdCall?

    var body: some View {
        HStack(spacing: 12) {
            NavigationLink {
                SpeciesDetailView(db: db, speciesId: species.id)
            } label: {
                HStack(spacing: 12) {
                    StickerView(urlString: species.stickerURL, size: 48)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(species.displayName)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(Color.ink)
                            .lineLimit(1)
                        if let call {
                            Text(subline(call))
                                .font(.caption)
                                .foregroundStyle(Color.inkSub)
                                .lineLimit(1)
                        }
                    }
                    Spacer(minLength: 4)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Button {
                play()
            } label: {
                Image(systemName: isCurrent && audio.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Color.moss)
                    .frame(width: 48, height: 48)
                    .background(Color.mossTint, in: Circle())
            }
            .buttonStyle(.plain)
            .disabled(call?.playURL == nil)
        }
        .padding(10)
        .glassCard(radius: 16)
        .onAppear { if call == nil { call = db.bestCall(for: species.id) } }
    }

    private func subline(_ call: BirdCall) -> String {
        var parts = [call.shortRef, call.displayType]
        if let len = call.lengthText { parts.append(len) }
        return parts.joined(separator: " · ")
    }

    private var isCurrent: Bool { audio.nowPlaying?.speciesId == species.id }

    private func play() {
        if isCurrent {
            audio.togglePlayPause()
            return
        }
        guard let call, let url = call.playURL else { return }
        audio.play(NowPlaying(url: url, title: species.displayName,
                              subtitle: call.displayType,
                              speciesId: species.id, stickerURL: species.stickerURL,
                              sonoURL: call.sonoURL,
                              licenseLine: call.licenseLine))
    }
}
