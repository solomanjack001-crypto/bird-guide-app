import SwiftUI

/// Tab 1 发现 （晨雾青谷， 方案 A): eyebrow + greeting header, glass
/// search pill, 今日之声 gradient card, 热门鸟鸣 horizontal cards,
/// 按生境探索 chips with a species grid.
struct DiscoverView: View {
    let db: BirdDatabase
    @EnvironmentObject var audio: AudioPlayer
    @EnvironmentObject var ownStickers: OwnStickerStore
    @State private var daily: SpeciesSummary?
    @State private var hot: [SpeciesSummary] = []
    @State private var habitat: HabitatBucket = .waterside
    @State private var habitatSpecies: [SpeciesSummary] = []

    /// 生境 chips (mock) mapped to AVONET habitat values.
    enum HabitatBucket: String, CaseIterable {
        case waterside = "水边"
        case forest = "林间"
        case urban = "城市公园"
        case mountain = "山地"
        case wetland = "湿地"

        var avonetHabitats: [String] {
            switch self {
            case .waterside: return ["Riverine", "Coastal"]
            case .forest: return ["Forest", "Woodland", "Shrubland"]
            case .urban: return ["Human Modified"]
            case .mountain: return ["Rock"]
            case .wetland: return ["Wetland", "Marine"]
            }
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header
                    if let daily {
                        todayCard(daily)
                            .padding(.top, 16)
                    }
                    sectionHeader("热门鸟鸣")
                    hotRow
                    sectionHeader("按生境探索")
                    habitatChips
                    habitatGrid
                        .padding(.top, 14)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
            .paperBackground()
            .toolbar(.hidden, for: .navigationBar)
            .task { await load() }
            // Page-scoped playback （泉 2026-11-20).
            .onDisappear { audio.pause() }
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(eyebrow)
                .font(.system(size: 12, weight: .semibold))
                .tracking(1)
                .foregroundStyle(Color.moss)
                .padding(.top, 14)
            Text(greeting)
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(Color.ink)
                .padding(.top, 3)
            Button {
                NotificationCenter.default.post(name: .switchToGuideSearch, object: nil)
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 14, weight: .semibold))
                    Text("搜索鸟名 / 学名 / 科目")
                    Spacer()
                }
                .font(.system(size: 14))
                .foregroundStyle(Color.inkSub)
                .padding(.horizontal, 16)
                .frame(height: 44)
                .glassCard(radius: 22)
            }
            .buttonStyle(.plain)
            .padding(.top, 16)
        }
    }

    private var eyebrow: String {
        // Locale-aware date line (e.g. 「11月19日 · 星期三」 /
        // "Wednesday, November 19") — the template adapts per locale.
        let f = DateFormatter()
        f.locale = Locale.current
        f.setLocalizedDateFormatFromTemplate("MMMMdEEEE")
        return f.string(from: Date())
    }

    private var greeting: String {
        switch Calendar.current.component(.hour, from: Date()) {
        case 5..<11: return String(localized: "早上好，观鸟人")
        case 11..<14: return String(localized: "中午好，观鸟人")
        case 14..<19: return String(localized: "下午好，观鸟人")
        default: return String(localized: "晚上好，观鸟人")
        }
    }

    // MARK: - 今日之声 gradient card

    private func todayCard(_ sp: SpeciesSummary) -> some View {
        ZStack {
            // Base layer: the whole card navigates to the species.
            NavigationLink {
                SpeciesDetailView(db: db, speciesId: sp.id)
            } label: {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(LinearGradient.todayCard)
            }
            .buttonStyle(.plain)
            // Passive content (taps fall through to the link).
            HStack(spacing: 14) {
                CutoutView(urlString: sp.displayImageURL(own: ownStickers), height: 70)
                    .frame(width: 70)
                VStack(alignment: .leading, spacing: 0) {
                    Text("今日之声")
                        .font(.system(size: 11, weight: .semibold))
                        .tracking(1)
                        .foregroundStyle(.white.opacity(0.85))
                    Text(sp.displayName)
                        .font(.system(size: 19, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .padding(.top, 2)
                    Text(sp.scientificName)
                        .font(.system(size: 11.5))
                        .italic()
                        .foregroundStyle(.white.opacity(0.8))
                        .lineLimit(1)
                        .padding(.top, 1)
                }
                Spacer(minLength: 0)
                EQBars(barCount: 4, height: 18,
                       playing: isDailyPlaying,
                       colors: [.white])
                    .opacity(0.9)
                // In-flow spacer for the play button overlayed below.
                Color.clear.frame(width: 46, height: 46)
            }
            .padding(20)
            .allowsHitTesting(false)
            // Play button layer (captures its own taps).
            HStack {
                Spacer()
                Button {
                    playDaily(sp)
                } label: {
                    Image(systemName: isDailyPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Color.mossDeep)
                        .frame(width: 46, height: 46)
                        .background(.white, in: Circle())
                        .shadow(color: .black.opacity(0.15), radius: 8, y: 4)
                }
                .buttonStyle(.plain)
            }
            .padding(20)
        }
        .shadow(color: Color(hex: 0x0FA898).opacity(0.32), radius: 14, y: 6)
    }

    private var isDailyPlaying: Bool {
        guard let daily, let np = audio.nowPlaying else { return false }
        return np.speciesId == daily.id && audio.isPlaying
    }

    private func playDaily(_ sp: SpeciesSummary) {
        if let np = audio.nowPlaying, np.speciesId == sp.id {
            audio.togglePlayPause()
            return
        }
        guard let call = db.bestCall(for: sp.id), let url = call.playURL else { return }
        audio.play(NowPlaying(url: url, title: sp.displayName,
                              subtitle: call.displayType,
                              speciesId: sp.id, stickerURL: sp.displayImageURL(own: ownStickers),
                              sonoURL: call.displaySonoURL,
                              licenseLine: call.licenseLine))
    }

    // MARK: - 热门鸟鸣

    private func sectionHeader(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .font(.system(size: 18, weight: .bold))
            .foregroundStyle(Color.ink)
            .padding(.top, 22)
    }

    private var hotRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(hot) { sp in
                    NavigationLink {
                        SpeciesDetailView(db: db, speciesId: sp.id)
                    } label: {
                        VStack(spacing: 0) {
                            CutoutView(urlString: sp.displayImageURL(own: ownStickers), height: 64)
                                .padding(.top, 14)
                            Text(sp.displayName)
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(Color.ink)
                                .lineLimit(1)
                                .padding(.top, 6)
                            Text(hotBadge(sp))
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(Color.mossDeep)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .background(Color.mossTint, in: Capsule())
                                .padding(.top, 6)
                        }
                        .frame(width: 108, height: 138)
                        .glassCard(radius: 20)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 4)
        }
        .padding(.horizontal, -24)
        .padding(.leading, 24)
        .padding(.top, 10)
    }

    private func hotBadge(_ sp: SpeciesSummary) -> String {
        // Truthful pill: A-grade availability is not in the summary
        // query, so show the recording count instead of claiming A 级.
        sp.displayCallCount > 0
            ? String(localized: "\(sp.displayCallCount.formatted()) 条录音")
            : String(localized: "暂无录音")
    }

    // MARK: - 按生境探索

    private var habitatChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(HabitatBucket.allCases, id: \.self) { bucket in
                    Button {
                        habitat = bucket
                        habitatSpecies = db.species(habitats: bucket.avonetHabitats, limit: 6)
                    } label: {
                        Text(LocalizedStringKey(bucket.rawValue))
                            .font(.system(size: 12.5, weight: .semibold))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .foregroundStyle(habitat == bucket ? .white : Color.mossDeep)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(habitat == bucket ? Color.moss : Color.glassFill, in: Capsule())
                            .overlay {
                                if habitat != bucket {
                                    Capsule().strokeBorder(Color.moss.opacity(0.22), lineWidth: 1)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 4)
        }
        .padding(.horizontal, -24)
        .padding(.leading, 24)
        .padding(.top, 10)
    }

    private var habitatGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            ForEach(habitatSpecies) { sp in
                NavigationLink {
                    SpeciesDetailView(db: db, speciesId: sp.id)
                } label: {
                    SpeciesGridCard(species: sp)
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - Data

    private func load() async {
        hot = db.topSpeciesByCalls(limit: 12)
        if habitatSpecies.isEmpty {
            habitatSpecies = db.species(habitats: habitat.avonetHabitats, limit: 6)
        }
        if let d = try? await BirdsAPI.dailyBird(), let sp = db.summary(for: d.species_id) {
            daily = sp
        } else {
            // Offline fallback: rotate the hot pool by day of year.
            let day = Calendar.current.ordinality(of: .day, in: .year, for: Date()) ?? 1
            if !hot.isEmpty { daily = hot[day % hot.count] }
        }
    }
}

extension Notification.Name {
    static let switchToGuideSearch = Notification.Name("birds.switchToGuideSearch")
    static let switchToGuideTab = Notification.Name("birds.switchToGuideTab")
}
