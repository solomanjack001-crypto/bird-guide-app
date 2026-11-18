import SwiftUI

/// Tab 3 播放： now-playing card (or empty state), 猜叫声 entry,
/// and a quick-listen list of featured species.
struct PlayTabView: View {
    let db: BirdDatabase
    @EnvironmentObject var audio: AudioPlayer
    @State private var featured: [SpeciesSummary] = []

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    nowSection
                    quizEntry
                    quickListen
                }
                .padding(16)
            }
            .paperBackground()
            .navigationTitle("播放")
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
                    .background(Color.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "waveform")
                        .font(.system(size: 36))
                        .foregroundStyle(Color.inkSub)
                    Text("还没有在播的录音")
                        .font(.subheadline)
                        .foregroundStyle(Color.inkSub)
                    Text("在图鉴里点任意一条叫声，就会从这里接着听")
                        .font(.caption)
                        .foregroundStyle(Color.inkSub)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
                .background(Color.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
    }

    private var quizEntry: some View {
        NavigationLink {
            QuizView()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "ear")
                    .font(.system(size: 22))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(Color.moss, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text("猜叫声")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Color.ink)
                    Text("听音辨鸟，五题一组")
                        .font(.caption)
                        .foregroundStyle(Color.inkSub)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(Color.inkSub)
            }
            .padding(12)
            .background(Color.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var quickListen: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: "精选速听")
            LazyVStack(spacing: 8) {
                ForEach(featured) { sp in
                    NavigationLink {
                        SpeciesDetailView(db: db, speciesId: sp.id)
                    } label: {
                        SpeciesListRow(species: sp, db: db)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
