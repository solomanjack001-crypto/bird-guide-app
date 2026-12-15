import Kingfisher
import SwiftUI

/// Grid card for the taxonomy browser （晨雾青谷 glass card, 方案 A).
struct SpeciesGridCard: View {
    let species: SpeciesSummary
    @EnvironmentObject var ownStickers: OwnStickerStore

    var body: some View {
        VStack(alignment: .center, spacing: 0) {
            CutoutView(urlString: species.displayImageURL(own: ownStickers), height: 78)
            Text(species.displayName)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(Color.ink)
                .lineLimit(1)
                .padding(.top, 8)
            Text(species.scientificName)
                .font(.system(size: 10.5))
                .italic()
                .foregroundStyle(Color.inkSub)
                .lineLimit(1)
                .padding(.top, 1)
            if species.displayCallCount > 0 {
                Text("\(species.displayCallCount.formatted()) 条录音")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(Color.mossDeep)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Color.mossTint, in: Capsule())
                    .padding(.top, 7)
            } else if let iucn = species.iucn {
                Badge(text: iucnLabel(iucn), fill: Color.iucn(iucn))
                    .padding(.top, 7)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 10)
        .padding(.vertical, 14)
        .glassCard(radius: 20)
    }
}

/// List card with an inline play button when a call exists.
struct SpeciesListRow: View {
    let species: SpeciesSummary
    let db: BirdDatabase
    @EnvironmentObject var audio: AudioPlayer
    @EnvironmentObject var ownStickers: OwnStickerStore
    @EnvironmentObject var lifeList: LifeListStore

    var body: some View {
        HStack(spacing: 12) {
            StickerView(urlString: species.displayImageURL(own: ownStickers), size: 56)
                .overlay(alignment: .bottomTrailing) {
                    if lifeList.contains(species.id) {
                        Image(systemName: "checkmark.circle.fill")
                            .symbolRenderingMode(.palette)
                            .foregroundStyle(.white, Color.moss)
                            .font(.system(size: 15))
                            .offset(x: 3, y: 3)
                    }
                }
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
                if let fam = species.familyDisplay {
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
        .glassCard(radius: 16)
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
        guard let call = db.bestCall(for: species.id), let url = call.playURL else { return }
        audio.play(NowPlaying(url: url, title: species.displayName,
                              subtitle: call.displayType,
                              speciesId: species.id, stickerURL: species.displayImageURL(own: ownStickers),
                              sonoURL: call.displaySonoURL,
                              licenseLine: call.licenseLine))
    }
}

/// One recording row （晨雾青谷 style): wide sonogram strip, type +
/// meta line, circular outline play button. Playback state lives on
/// the row itself （泉， 2026-11-19: no bottom player bar) — active row
/// is tinted, its button becomes a filled pause, and a thin amber
/// progress line runs under the sonogram.
struct CallRow: View {
    let call: BirdCall
    let speciesName: String
    let stickerURL: String?
    /// Recordings page shows the per-row license line; the detail page
    /// has a dedicated 许可信息 card instead.
    var showsLicense: Bool = false
    @EnvironmentObject var audio: AudioPlayer
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Spring pop scale for the play/pause button on toggle.
    @State private var buttonScale: CGFloat = 1
    /// Breathing phase for the gradient ring while playing.
    @State private var ringPulse = false

    var body: some View {
        HStack(spacing: 12) {
            thumb
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(call.displayType)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Color.ink)
                        .lineLimit(1)
                    if call.isFeatured {
                        Badge(text: String(localized: "精选"), fill: Color.ochre)
                    }
                }
                Text(metaLine)
                    .font(.system(size: 11))
                    .foregroundStyle(Color.inkSub)
                    .lineLimit(1)
                if let placeDateLine {
                    Text(placeDateLine)
                        .font(.system(size: 11))
                        .foregroundStyle(Color.inkSub)
                        .lineLimit(1)
                }
                if showsLicense {
                    Text(call.licenseLine)
                        .font(.caption2)
                        .foregroundStyle(Color.inkSub)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 4)
            Button {
                toggle()
            } label: {
                Group {
                    if isActive && audio.isLoading {
                        // Connecting/buffering: say so, instead of a
                        // pause glyph over silence （泉 2026-11-21).
                        ProgressView()
                            .controlSize(.small)
                            .tint(.white)
                    } else {
                        Image(systemName: icon)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(isActive ? .white : Color.moss)
                            .contentTransition(.symbolEffect(.replace))
                    }
                }
                .frame(width: 36, height: 36)
                .background(isActive ? Color.moss : Color.card, in: Circle())
                .overlay {
                    if !isActive {
                        Circle().strokeBorder(Color.moss, lineWidth: 1.5)
                    }
                }
                // Playing: 青碧 → 晨光琥珀 gradient ring breathing
                // around the button (scale/opacity only, no layout
                // impact); gone the moment playback pauses.
                .overlay {
                    if isActive && audio.isPlaying && !reduceMotion {
                        Circle()
                            .strokeBorder(
                                AngularGradient(
                                    colors: [Color.moss, Color.priBright, Color.ochre, Color.moss],
                                    center: .center),
                                lineWidth: 2)
                            .frame(width: 42, height: 42)
                            .scaleEffect(ringPulse ? 1.10 : 1.0)
                            .opacity(ringPulse ? 0.35 : 0.9)
                            .onAppear {
                                withAnimation(.easeInOut(duration: 1.1)
                                    .repeatForever(autoreverses: true)) {
                                    ringPulse = true
                                }
                            }
                            .onDisappear { ringPulse = false }
                    }
                }
                .scaleEffect(buttonScale)
                .animation(reduceMotion ? nil
                           : .spring(response: 0.32, dampingFraction: 0.5),
                           value: icon)
                // 36pt visual on a 44pt touch target.
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(call.playURL == nil)
            .opacity(call.playURL == nil ? 0.35 : 1)
            if call.playURL != nil {
                // Full player lives behind this expand affordance now
                // that the row itself toggles playback.
                Button {
                    toggle(openPlayer: true)
                } label: {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color.inkSub)
                        .frame(width: 30, height: 30)
                        .frame(width: 40, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(isActive ? Color.mossTint.opacity(0.55) : Color.glassFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Color.glassBorder, lineWidth: 1.5)
        )
        .shadow(color: Color.glassShadow, radius: 15, x: 0, y: 5)
        .contentShape(Rectangle())
        .onTapGesture {
            // Row tap toggles playback in place （泉 2026-11-21: 列表
            // 点击就能播）; the full player opens from the expand
            // button at the trailing edge.
            toggle()
        }
    }

    /// Waveform strip (96×30, mock `.a-rec img`): the native bars in
    /// every state （泉 2026-11-21) — the frame animation's initial
    /// frame at rest, bouncing while THIS row plays, no background,
    /// no sonogram image anywhere in the app. Thin amber progress
    /// line under the strip while active.
    private var thumb: some View {
        ZStack {
            WaveformView(seed: call.sourceRecordingId,
                         progress: isActive && audio.isPlaying ? 1 : 0,
                         barCount: 20,
                         tinted: Color(hex: 0x74C69D), base: Color(hex: 0x74C69D),
                         animating: isActive && audio.isPlaying,
                         flowingGradient: true)
                .padding(.horizontal, 6)
        }
        .frame(width: 96, height: 30)
        .clipped()
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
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

    private var metaLine: String {
        var parts: [String] = []
        if let q = call.quality, !q.isEmpty { parts.append(String(localized: "\(q) 级")) }
        if let len = call.lengthText { parts.append(len) }
        if call.source == "inaturalist" { parts.append("iNaturalist") }
        return parts.joined(separator: " · ")
    }

    /// Recording place + date on their own sub-line under the meta
    /// line （泉 2026-11-24), the stored strings shown as-is; each
    /// part appears only when present, and there is no line at all
    /// when the pack has neither. (Place/date used to ride inside
    /// metaLine — they moved here so nothing prints twice.)
    private var placeDateLine: String? {
        var parts: [String] = []
        if let country = call.country, !country.isEmpty { parts.append(country) }
        if let date = call.recordedDate, !date.isEmpty { parts.append(date) }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private var isActive: Bool { audio.nowPlaying?.url == call.playURL && call.playURL != nil }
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
        guard let url = call.playURL else { return }
        popButton()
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
                              sonoURL: call.displaySonoURL,
                              licenseLine: call.licenseLine))
        if openPlayer {
            NotificationCenter.default.post(name: .openFullPlayer, object: nil)
        }
    }

    /// Spring pop on toggle: scale overshoots to 1.22, then the
    /// spring settles it back to 1. Reduce Motion keeps only the
    /// icon/state switch.
    private func popButton() {
        guard !reduceMotion else { return }
        withAnimation(.spring(response: 0.22, dampingFraction: 0.45)) {
            buttonScale = 1.22
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.5)) {
                buttonScale = 1
            }
        }
    }
}

extension Notification.Name {
    static let openFullPlayer = Notification.Name("birds.openFullPlayer")
}

/// Section header (mock `.a-sec-h`): 18/800 ink.
struct SectionTitle: View {
    let text: LocalizedStringKey
    var body: some View {
        Text(text)
            .font(.system(size: 18, weight: .bold))
            .foregroundStyle(Color.ink)
    }
}
