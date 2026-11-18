import SwiftUI

/// Grid card for the taxonomy browser （标本柜 style, spec 01 §七.2).
struct SpeciesGridCard: View {
    let species: SpeciesSummary

    var body: some View {
        VStack(alignment: .center, spacing: 6) {
            StickerView(urlString: species.stickerURL, size: 64)
            Text(species.displayName)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Color.ink)
                .lineLimit(1)
            Text(species.scientificName)
                .font(.caption2)
                .italic()
                .foregroundStyle(Color.inkSub)
                .lineLimit(1)
            if species.displayCallCount > 0 {
                Badge(text: "♪ \(species.displayCallCount) 条录音", fill: Color.mossTint, foreground: Color.mossDeep)
            } else if let iucn = species.iucn {
                Badge(text: iucnLabel(iucn), fill: Color.iucn(iucn))
            }
        }
        .frame(maxWidth: .infinity)
        .padding(10)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

/// List card 72pt (spec 01 §六.1) with an inline play button when a call exists.
struct SpeciesListRow: View {
    let species: SpeciesSummary
    let db: BirdDatabase
    @EnvironmentObject var audio: AudioPlayer

    var body: some View {
        HStack(spacing: 12) {
            StickerView(urlString: species.stickerURL, size: 56)
            VStack(alignment: .leading, spacing: 2) {
                Text(species.displayName)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Color.ink)
                    .lineLimit(1)
                Text(species.scientificName)
                    .font(.subheadline)
                    .italic()
                    .foregroundStyle(Color.inkSub)
                    .lineLimit(1)
                if let fam = species.familyZh ?? species.familyEn {
                    Text(fam)
                        .font(.caption)
                        .foregroundStyle(Color.inkSub)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 4)
            if let iucn = species.iucn {
                Badge(text: iucnLabel(iucn), fill: Color.iucn(iucn))
            }
            if species.hasCalls {
                Button {
                    playBest()
                } label: {
                    Image(systemName: isCurrent ? "pause.circle.fill" : "play.circle")
                        .font(.system(size: 30))
                        .foregroundStyle(Color.moss)
                        .frame(width: 40, height: 40)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .frame(minHeight: 72)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .contentShape(Rectangle())
    }

    private var isCurrent: Bool {
        guard let np = audio.nowPlaying else { return false }
        return np.speciesId == species.id && audio.isPlaying
    }

    private func playBest() {
        if let np = audio.nowPlaying, np.speciesId == species.id {
            audio.togglePlayPause()
            return
        }
        guard let call = db.bestCall(for: species.id), let url = call.fileURL else { return }
        audio.play(NowPlaying(url: url, title: species.displayName,
                              subtitle: call.displayType,
                              speciesId: species.id, stickerURL: species.stickerURL,
                              licenseLine: call.licenseLine))
    }
}

/// One recording row: inline play, waveform thumb, license line (spec 02 §3.3/§5.3).
struct CallRow: View {
    let call: BirdCall
    let speciesName: String
    let stickerURL: String?
    @EnvironmentObject var audio: AudioPlayer

    var body: some View {
        HStack(spacing: 12) {
            thumb
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text("\(call.shortRef) · \(call.displayType)")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color.ink)
                        .lineLimit(1)
                    if call.isFeatured {
                        Badge(text: "精选", fill: Color.ochre)
                    }
                }
                HStack(spacing: 6) {
                    if let q = call.quality, !q.isEmpty {
                        Text(q)
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 20, height: 20)
                            .background(Color.quality(q), in: Circle())
                    }
                    if let len = call.lengthText {
                        Text(len).font(.caption.monospacedDigit()).foregroundStyle(Color.inkSub)
                    }
                    if let country = call.country, !country.isEmpty {
                        Text(country).font(.caption).foregroundStyle(Color.inkSub).lineLimit(1)
                    }
                }
                if let date = call.recordedDate, !date.isEmpty {
                    Text(date).font(.caption2).foregroundStyle(Color.inkSub)
                }
                Text(call.licenseLine)
                    .font(.caption2)
                    .foregroundStyle(Color.inkSub)
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            Button {
                toggle()
            } label: {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Color.moss)
                    .frame(width: 48, height: 48)
                    .background(Color.mossTint, in: Circle())
            }
            .buttonStyle(.plain)
            .disabled(call.fileURL == nil)
        }
        .padding(10)
        .background(isActive ? Color.mossTint.opacity(0.45) : Color.card,
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .contentShape(Rectangle())
        .onTapGesture {
            // Tapping the row body opens the full player for this call.
            if call.fileURL != nil { toggle(openPlayer: true) }
        }
    }

    /// Sonogram thumbnail (real XC sonogram on datapack v1.3+, otherwise a
    /// pseudo-waveform on the dark player well, like the prototype's
    /// placeholder). Thin ochre progress line while playing.
    private var thumb: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.playerWell)
            if let sono = call.sonoURL, let sonoURL = URL(string: sono) {
                AsyncImage(url: sonoURL) { phase in
                    switch phase {
                    case .success(let img):
                        img.resizable().scaledToFill()
                    default:
                        WaveformView(seed: call.sourceRecordingId, progress: 0, barCount: 20,
                                     tinted: Color(hex: 0x74C69D), base: Color(hex: 0x3E4A3E))
                            .padding(.horizontal, 6)
                    }
                }
            } else {
                WaveformView(seed: call.sourceRecordingId, progress: 0, barCount: 20,
                             tinted: Color(hex: 0x74C69D), base: Color(hex: 0x3E4A3E))
                    .padding(.horizontal, 6)
            }
        }
        .frame(width: 96, height: 56)
        .clipped()
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(alignment: .bottomLeading) {
            if isActive {
                GeometryReader { geo in
                    Rectangle()
                        .fill(Color.ochre)
                        .frame(width: geo.size.width * progress, height: 2.5)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                }
            }
        }
    }

    private var isActive: Bool { audio.nowPlaying?.url == call.fileURL && call.fileURL != nil }
    private var icon: String {
        if isActive && audio.isPlaying { return "pause.fill" }
        if isActive && audio.loadFailed { return "exclamationmark" }
        return "play.fill"
    }
    private var progress: Double {
        guard isActive, audio.duration > 0 else { return 0 }
        return audio.currentTime / audio.duration
    }

    private func toggle(openPlayer: Bool = false) {
        guard let url = call.fileURL else { return }
        if isActive {
            if openPlayer {
                NotificationCenter.default.post(name: .openFullPlayer, object: nil)
            } else {
                audio.togglePlayPause()
            }
            return
        }
        audio.play(NowPlaying(url: url, title: speciesName,
                              subtitle: call.displayType,
                              speciesId: call.speciesId, stickerURL: stickerURL,
                              licenseLine: call.licenseLine))
        if openPlayer {
            NotificationCenter.default.post(name: .openFullPlayer, object: nil)
        }
    }
}

extension Notification.Name {
    static let openFullPlayer = Notification.Name("birds.openFullPlayer")
}

/// Big section title used across tabs.
struct SectionTitle: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.system(size: 20, weight: .semibold))
            .foregroundStyle(Color.ink)
    }
}
