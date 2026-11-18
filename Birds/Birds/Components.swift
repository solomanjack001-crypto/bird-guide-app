import SwiftUI

/// Grid card for the taxonomy browser （标本柜 style, spec 01 §七.2).
struct SpeciesGridCard: View {
    let species: SpeciesSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            StickerView(urlString: species.stickerURL, size: 64)
                .frame(maxWidth: .infinity)
            Text(species.displayName)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Color.ink)
                .lineLimit(1)
            Text(species.scientificName)
                .font(.caption2)
                .italic()
                .foregroundStyle(Color.inkSub)
                .lineLimit(1)
            HStack(spacing: 4) {
                if let iucn = species.iucn {
                    Badge(text: iucn, fill: Color.iucn(iucn))
                }
                if species.hasCalls {
                    Badge(text: "♪ \(species.callCount)", fill: Color.mossTint, foreground: Color.mossDeep)
                }
                Spacer(minLength: 0)
            }
        }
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
                Badge(text: iucn, fill: Color.iucn(iucn))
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
            Button {
                toggle()
            } label: {
                Image(systemName: icon)
                    .font(.system(size: 26))
                    .foregroundStyle(Color.moss)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .disabled(call.fileURL == nil)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    if let q = call.quality {
                        Badge(text: "质量 \(q)", fill: Color.quality(q))
                    }
                    if call.callType?.isEmpty == false {
                        Badge(text: call.displayType, fill: Color.mossTint, foreground: Color.mossDeep)
                    }
                    if call.isFeatured {
                        Badge(text: "精选", fill: Color.ochre)
                    }
                    Spacer(minLength: 0)
                    if let len = call.lengthText {
                        Text(len).font(.caption.monospacedDigit()).foregroundStyle(Color.inkSub)
                    }
                }
                if let sono = call.sonoURL, let sonoURL = URL(string: sono) {
                    // Real sonogram from xeno-canto (datapack v1.3+), with a
                    // thin progress bar while this row is playing.
                    AsyncImage(url: sonoURL) { phase in
                        switch phase {
                        case .success(let img):
                            img.resizable().scaledToFill()
                        default:
                            WaveformView(seed: call.sourceRecordingId, progress: 0, barCount: 36,
                                         tinted: Color.ochre, base: Color.inkSub.opacity(0.35))
                        }
                    }
                    .frame(height: 24)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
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
                } else {
                    WaveformView(seed: call.sourceRecordingId,
                                 progress: progress, barCount: 36,
                                 tinted: Color.ochre, base: Color.inkSub.opacity(0.35))
                        .frame(height: 24)
                }
                Text(call.licenseLine)
                    .font(.caption2)
                    .foregroundStyle(Color.inkSub)
                    .lineLimit(1)
                if let meta = metaLine {
                    Text(meta).font(.caption2).foregroundStyle(Color.inkSub).lineLimit(1)
                }
            }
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

    private var metaLine: String? {
        var parts: [String] = []
        if let country = call.country, !country.isEmpty { parts.append(country) }
        if let date = call.recordedDate, !date.isEmpty { parts.append(date) }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private var isActive: Bool { audio.nowPlaying?.url == call.fileURL && call.fileURL != nil }
    private var icon: String {
        if isActive && audio.isPlaying { return "pause.circle.fill" }
        if isActive && audio.loadFailed { return "exclamationmark.circle" }
        return "play.circle.fill"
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
