import SwiftUI

/// Tab 1 发现 (spec 02 §3.1): greeting header, 今日精选 cards,
/// 随机听一鸟， 分类速览.
struct DiscoverView: View {
    let db: BirdDatabase
    @EnvironmentObject var audio: AudioPlayer
    @State private var daily: SpeciesSummary?
    @State private var featured: [SpeciesSummary] = []

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    header
                    featuredSection
                    randomButton
                    ordersSection
                }
                .padding(16)
            }
            .paperBackground()
            .navigationTitle("发现")
            .task { await load() }
        }
    }

    // MARK: - Sections

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(greeting)
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(Color.ink)
            Text(dateLine)
                .font(.subheadline)
                .foregroundStyle(Color.inkSub)
            // Search entry: jumps to the 图鉴 tab's search (spec keeps search there).
            Button {
                NotificationCenter.default.post(name: .switchToGuideSearch, object: nil)
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                    Text("搜索中文名 / 学名 / 科目")
                    Spacer()
                }
                .font(.subheadline)
                .foregroundStyle(Color.inkSub)
                .padding(.horizontal, 12)
                .frame(height: 40)
                .background(Color.searchFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
            .padding(.top, 8)
        }
    }

    private var featuredSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(text: "今日精选")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(featuredCards) { sp in
                        NavigationLink {
                            SpeciesDetailView(db: db, speciesId: sp.id)
                        } label: {
                            FeaturedCard(species: sp, isDaily: sp.id == daily?.id)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var randomButton: some View {
        Button {
            guard let sp = db.randomSpeciesWithCall(),
                  let call = db.bestCall(for: sp.id),
                  let url = call.fileURL else { return }
            audio.play(NowPlaying(url: url, title: sp.displayName,
                                  subtitle: call.callType ?? "叫声",
                                  speciesId: sp.id, stickerURL: sp.stickerURL,
                                  licenseLine: call.licenseLine))
            NotificationCenter.default.post(name: .openFullPlayer, object: nil)
        } label: {
            HStack {
                Image(systemName: "dice")
                Text("随机听一鸟")
                    .font(.system(size: 17, weight: .semibold))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 50, maxHeight: 50)
            .background(Color.ochre, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var ordersSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(text: "分类速览")
            LazyVStack(spacing: 8) {
                ForEach(db.orderGroups()) { order in
                    NavigationLink {
                        OrderFamiliesPage(db: db, order: order)
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(order.displayName)
                                    .font(.system(size: 16, weight: .medium))
                                    .foregroundStyle(Color.ink)
                                Text(order.nameEn)
                                    .font(.caption)
                                    .foregroundStyle(Color.inkSub)
                            }
                            Spacer()
                            Text("\(order.count) 种")
                                .font(.caption)
                                .foregroundStyle(Color.inkSub)
                            Image(systemName: "chevron.right")
                                .font(.caption2)
                                .foregroundStyle(Color.inkSub)
                        }
                        .padding(.horizontal, 12)
                        .frame(height: 52)
                        .background(Color.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - Data

    private var featuredCards: [SpeciesSummary] {
        var cards: [SpeciesSummary] = []
        if let daily { cards.append(daily) }
        for sp in featured where sp.id != daily?.id {
            cards.append(sp)
        }
        return Array(cards.prefix(6))
    }

    private var greeting: String {
        switch Calendar.current.component(.hour, from: Date()) {
        case 5..<11: return "早上好，来听鸟鸣"
        case 11..<14: return "中午好，歇歇耳朵"
        case 14..<19: return "下午好，听听鸟鸣"
        default: return "晚上好，夜里也有鸟声"
        }
    }

    private var dateLine: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "M月d日 EEEE"
        return f.string(from: Date())
    }

    private func load() async {
        featured = db.featuredSpecies()
        if let d = try? await BirdsAPI.dailyBird(), let sp = db.summary(for: d.species_id) {
            daily = sp
        } else {
            // Offline fallback: rotate the featured pool by day of year.
            let day = Calendar.current.ordinality(of: .day, in: .year, for: Date()) ?? 1
            if !featured.isEmpty { daily = featured[day % featured.count] }
        }
    }
}

/// Horizontal featured card (180pt tall, spec 02 §3.1).
struct FeaturedCard: View {
    let species: SpeciesSummary
    var isDaily = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                if isDaily {
                    Badge(text: "今日之声", fill: Color.ochre)
                }
                Spacer()
                if let iucn = species.iucn {
                    Badge(text: iucn, fill: Color.iucn(iucn))
                }
            }
            StickerView(urlString: species.stickerURL, size: 84)
                .frame(maxWidth: .infinity)
            Text(species.displayName)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Color.ink)
                .lineLimit(1)
            Text(species.scientificName)
                .font(.caption)
                .italic()
                .foregroundStyle(Color.inkSub)
                .lineLimit(1)
        }
        .padding(12)
        .frame(width: 168, height: 196, alignment: .top)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

extension Notification.Name {
    static let switchToGuideSearch = Notification.Name("birds.switchToGuideSearch")
}
