import SwiftUI

/// Tab 1 发现 (spec 02 §3.1): greeting header, 今日精选 cards,
/// 随机听一鸟， 分类速览.
struct DiscoverView: View {
    let db: BirdDatabase
    @EnvironmentObject var audio: AudioPlayer
    @State private var daily: SpeciesSummary?
    @State private var featured: [SpeciesSummary] = []
    /// Per-order thumbnail + family summary for 分类速览 rows.
    @State private var orderMeta: [String: (thumb: String?, famLine: String)] = [:]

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
            Text(subline)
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
            HStack(alignment: .firstTextBaseline) {
                SectionTitle(text: "今日精选")
                Spacer()
                Button {
                    NotificationCenter.default.post(name: .switchToGuideTab, object: nil)
                } label: {
                    Text("去图鉴 ›")
                        .font(.subheadline)
                        .foregroundStyle(Color.moss)
                }
                .buttonStyle(.plain)
            }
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
                                  subtitle: call.displayType,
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
                        HStack(spacing: 12) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(Color.mossTint)
                                if let thumb = orderMeta[order.nameEn]?.thumb, let url = URL(string: thumb) {
                                    AsyncImage(url: url) { img in
                                        img.resizable().scaledToFit()
                                    } placeholder: {
                                        Image(systemName: "bird").foregroundStyle(Color.moss)
                                    }
                                    .padding(5)
                                } else {
                                    Image(systemName: "bird").foregroundStyle(Color.moss)
                                }
                            }
                            .frame(width: 44, height: 44)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(order.displayName)
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(Color.ink)
                                Text(orderMeta[order.nameEn]?.famLine ?? order.nameEn)
                                    .font(.caption)
                                    .foregroundStyle(Color.inkSub)
                                    .lineLimit(1)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption2)
                                .foregroundStyle(Color.inkSub)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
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
        case 5..<11: return "早上好，观鸟人"
        case 11..<14: return "中午好，观鸟人"
        case 14..<19: return "下午好，观鸟人"
        default: return "晚上好，观鸟人"
        }
    }

    private var subline: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "M月d日 · EEEE"
        var s = f.string(from: Date())
        if !featuredCards.isEmpty {
            s += " · 今日推荐 \(featuredCards.count) 位「鸣唱主角」"
        }
        return s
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
        if orderMeta.isEmpty {
            var meta: [String: (thumb: String?, famLine: String)] = [:]
            for order in db.orderGroups() {
                let fams = db.familyGroups(orderEn: order.nameEn)
                let names = fams.prefix(3).map { $0.displayName }.joined(separator: " · ")
                meta[order.nameEn] = (db.firstSticker(inOrder: order.nameEn),
                                      "\(names) · \(fams.count) 科 · \(order.count) 种")
            }
            orderMeta = meta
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
                    Badge(text: iucnLabel(iucn), fill: Color.iucn(iucn))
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
    static let switchToGuideTab = Notification.Name("birds.switchToGuideTab")
}
