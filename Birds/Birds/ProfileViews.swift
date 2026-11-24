import StoreKit
import SwiftUI

/// Tab 我的 （晨雾青谷， 方案 A): glass profile header, three real
/// stats （收藏 / 听过 / 猜叫声正确率）, favorites mini-grid, and
/// settings rows. All numbers come from local state — no fake data.
struct MineView: View {
    let db: BirdDatabase
    @EnvironmentObject var favorites: FavoritesStore
    @EnvironmentObject var pack: DataPackManager
    @EnvironmentObject var audio: AudioPlayer
    @EnvironmentObject var entitlement: EntitlementStore
    @EnvironmentObject var ownStickers: OwnStickerStore
    @EnvironmentObject var lifeList: LifeListStore
    @State private var showPaywall = false
    @Environment(\.requestReview) private var requestReview
    @AppStorage("appearance") private var appearance = 0
    @AppStorage("stats.heardCount") private var heardCount = 0
    @AppStorage("stats.quizAttempts") private var quizAttempts = 0
    @AppStorage("stats.quizCorrect") private var quizCorrect = 0

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header
                    profileCard
                        .padding(.top, 16)
                    statsRow
                        .padding(.top, 14)
                    favoritesSection
                    lifeListCard
                        .padding(.top, 18)
                    fullVersionCard
                        .padding(.top, 14)
#if DEBUG
                    debugCard
                        .padding(.top, 14)
#endif
                    rowsCard
                        .padding(.top, 14)
                    appearanceCard
                        .padding(.top, 14)
                    aboutCard
                        .padding(.top, 14)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
            .paperBackground()
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showPaywall) { PaywallView() }
            .onAppear {
                // Rating trigger B calm moment: claim the pending
                // 10-species milestone prompt when the user lands on
                // 我的 (gates in RatingPrompt still apply).
                if RatingPrompt.speciesMilestonePending,
                   RatingPrompt.claim(isPlaying: audio.isPlaying) {
                    requestReview()
                }
            }
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("观鸟第 \(birdingDays) 天")
                .font(.system(size: 12, weight: .semibold))
                .tracking(1)
                .foregroundStyle(Color.moss)
                .padding(.top, 14)
            Text("我的")
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(Color.ink)
                .padding(.top, 3)
        }
    }

    private var birdingDays: Int {
        let first = UserDefaults.standard.double(forKey: "stats.firstDay")
        guard first > 0 else { return 1 }
        let days = Calendar.current.dateComponents(
            [.day],
            from: Calendar.current.startOfDay(for: Date(timeIntervalSince1970: first)),
            to: Calendar.current.startOfDay(for: Date())).day ?? 0
        return days + 1
    }

    private var profileCard: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().fill(Color.card)
                    .shadow(color: Color.glassShadow, radius: 6, y: 2)
                CutoutView(urlString: db.summary(for: "Zosterops_japonicus")?.displayImageURL(own: ownStickers), height: 44)
            }
            .frame(width: 58, height: 58)
            VStack(alignment: .leading, spacing: 2) {
                Text("观鸟人")
                    .font(.system(size: 19, weight: .bold))
                    .foregroundStyle(Color.ink)
                Text("已收藏 \(favorites.ids.count) 种 · 听过 \(heardCount) 条录音")
                    .font(.system(size: 12))
                    .foregroundStyle(Color.inkSub)
            }
            Spacer(minLength: 0)
        }
        .padding(20)
        .glassCard(radius: 26)
    }

    private var statsRow: some View {
        HStack(spacing: 8) {
            statCell("\(favorites.ids.count)", "收藏鸟种")
            statCell("\(heardCount)", "听过录音")
            statCell(quizAttempts > 0 ? "\(Int((Double(quizCorrect) / Double(quizAttempts) * 100).rounded()))%" : "—",
                     "猜叫声正确率")
        }
    }

    private func statCell(_ value: String, _ label: LocalizedStringKey) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(Color.mossDeep)
            Text(label)
                .font(.system(size: 10.5))
                .foregroundStyle(Color.inkSub)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .glassCard(radius: 16)
    }

    // MARK: - Favorites

    private var favoritesSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                SectionTitle(text: "我的收藏")
                Spacer()
                if !favorites.ids.isEmpty {
                    NavigationLink {
                        FavoritesPage(db: db)
                    } label: {
                        Text("全部 \(favorites.ids.count) ›")
                            .font(.system(size: 12))
                            .foregroundStyle(Color.inkSub)
                    }
                }
            }
            .padding(.top, 22)
            if favorites.ids.isEmpty {
                Text("在物种详情页点右上角的心形，就会收进这里。")
                    .font(.system(size: 12.5))
                    .foregroundStyle(Color.inkSub)
                    .padding(.top, 10)
            } else {
                HStack(spacing: 10) {
                    ForEach(favorites.ids.prefix(4), id: \.self) { id in
                        if let sp = db.summary(for: id) {
                            NavigationLink {
                                SpeciesDetailView(db: db, speciesId: id)
                            } label: {
                                VStack(spacing: 0) {
                                    CutoutView(urlString: sp.displayImageURL(own: ownStickers), height: 48)
                                        .padding(.top, 10)
                                    Text(sp.displayName)
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(Color.inkSub)
                                        .lineLimit(1)
                                        .padding(.top, 3)
                                        .padding(.bottom, 8)
                                        .padding(.horizontal, 4)
                                }
                                .frame(maxWidth: .infinity)
                                .glassCard(radius: 16)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.top, 14)
            }
        }
    }

    // MARK: - Life list

    /// 见过清单 summary card: total seen + this year's additions,
    /// the three most recent sightings as sticker thumbnails
    /// (sticker-first chain), tapping through to the full list.
    private var lifeListCard: some View {
        NavigationLink {
            LifeListView(db: db)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 14))
                    .foregroundStyle(Color.mossDeep)
                    .frame(width: 30, height: 30)
                    .background(Color.mossTint, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text("见过清单")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Color.ink)
                    Text(lifeListSummaryText)
                        .font(.system(size: 12))
                        .foregroundStyle(Color.inkSub)
                }
                Spacer(minLength: 0)
                HStack(spacing: -10) {
                    ForEach(lifeList.recent(3)) { entry in
                        if let sp = db.summary(for: entry.speciesId) {
                            StickerView(urlString: sp.displayImageURL(own: ownStickers), size: 40)
                        }
                    }
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color.inkSub.opacity(0.6))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .glassCard(radius: 20)
    }

    private var lifeListSummaryText: String {
        var parts = [String(format: String(localized: "共见过 %d 种"), lifeList.entries.count)]
        if lifeList.thisYearCount > 0 {
            parts.append("\(String(localized: "本年新增")) \(lifeList.thisYearCount)")
        }
        return parts.joined(separator: " · ")
    }

    // MARK: - Full version

    /// Paywall entry: locked users get a tappable row into the
    /// purchase sheet; owners see a plain status row.
    private var fullVersionCard: some View {
        VStack(spacing: 0) {
            if entitlement.unlocked {
                row(icon: "checkmark.seal.fill", title: "已解锁完整版", trailing: "")
            } else {
                Button {
                    showPaywall = true
                } label: {
                    row(icon: "lock.fill", title: "解锁完整版", trailing: "")
                }
                .buttonStyle(.plain)
            }
        }
        .glassCard(radius: 20)
    }

#if DEBUG
    // MARK: - Debug (DEBUG builds only)

    /// Manual entitlement override for previewing the full
    /// (paid) experience before the App Store Connect product
    /// exists. Compiled out of release builds entirely.
    private var debugCard: some View {
        HStack(spacing: 12) {
            Image(systemName: "wrench.and.screwdriver")
                .font(.system(size: 14))
                .foregroundStyle(Color.mossDeep)
                .frame(width: 30, height: 30)
                .background(Color.mossTint, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            Text(verbatim: "调试解锁 · Unlock all (DEBUG)")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color.ink)
            Spacer()
            Toggle("", isOn: Binding(
                get: { entitlement.debugUnlocked },
                set: { entitlement.setDebugUnlocked($0) }
            ))
            .labelsHidden()
            .tint(Color.mossDeep)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .glassCard(radius: 20)
    }
#endif

    // MARK: - Rows

    private var rowsCard: some View {
        VStack(spacing: 0) {
            Button {
                Task { await pack.bootstrap() }
            } label: {
                row(icon: "arrow.down.circle", title: "离线数据包",
                    trailing: pack.packVersion.map { "v\($0)" } ?? "")
            }
            .buttonStyle(.plain)
            Divider().background(Color.hairline).padding(.leading, 58)
            NavigationLink {
                AttributionView(db: db)
            } label: {
                row(icon: "doc.text", title: "图片与录音许可说明", trailing: "")
            }
            .buttonStyle(.plain)
            Divider().background(Color.hairline).padding(.leading, 58)
            NavigationLink {
                FeedbackView()
            } label: {
                row(icon: "envelope", title: "反馈与纠错", trailing: "")
            }
            .buttonStyle(.plain)
        }
        .glassCard(radius: 20)
    }

    private func row(icon: String, title: LocalizedStringKey, trailing: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 14))
                .foregroundStyle(Color.mossDeep)
                .frame(width: 30, height: 30)
                .background(Color.mossTint, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color.ink)
            Spacer()
            if !trailing.isEmpty {
                Text(trailing)
                    .font(.system(size: 12))
                    .foregroundStyle(Color.inkSub)
            }
            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Color.inkSub.opacity(0.6))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .contentShape(Rectangle())
    }

    private var appearanceCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Image(systemName: "moon")
                    .font(.system(size: 14))
                    .foregroundStyle(Color.mossDeep)
                    .frame(width: 30, height: 30)
                    .background(Color.mossTint, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                Text("外观")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Color.ink)
            }
            Picker("主题", selection: $appearance) {
                Text("跟随系统").tag(0)
                Text("浅色").tag(1)
                Text("深色「夜巡」").tag(2)
            }
            .pickerStyle(.segmented)
        }
        .padding(16)
        .glassCard(radius: 20)
    }

    private var aboutCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            LabeledContent("数据包版本", value: pack.packVersion ?? "-")
            LabeledContent("物种总数", value: "11,011（AviList v2026）")
            LabeledContent("音频数据", value: "xeno-canto")
            LabeledContent("形态数据", value: "AVONET 2022")
            LabeledContent("应用版本", value: "0.1.0")
            Text("翠语是一本随身的世界鸟类图鉴：11,011 个物种的分类、分布、形态与叫声，全部离线可用。")
                .font(.footnote)
                .foregroundStyle(Color.inkSub)
        }
        .font(.subheadline)
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(radius: 20)
    }
}

struct FavoritesPage: View {
    let db: BirdDatabase
    @EnvironmentObject var favorites: FavoritesStore

    var body: some View {
        ScrollView {
            if favorites.ids.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "heart")
                        .font(.system(size: 40))
                        .foregroundStyle(Color.inkSub)
                    Text("还没有收藏")
                        .font(.headline)
                        .foregroundStyle(Color.ink)
                    Text("在物种详情页点右上角的心形，就会收进这里。")
                        .font(.subheadline)
                        .foregroundStyle(Color.inkSub)
                        .multilineTextAlignment(.center)
                }
                .padding(.top, 60)
                .frame(maxWidth: .infinity)
            } else {
                LazyVStack(spacing: 8) {
                    ForEach(favorites.ids, id: \.self) { id in
                        if let sp = db.summary(for: id) {
                            NavigationLink {
                                SpeciesDetailView(db: db, speciesId: id)
                            } label: {
                                SpeciesListRow(species: sp, db: db)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(16)
            }
        }
        .paperBackground()
        .navigationTitle("我的收藏")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct AttributionView: View {
    let db: BirdDatabase

    var body: some View {
        List(db.sources()) { src in
            VStack(alignment: .leading, spacing: 4) {
                Text(src.name).font(.headline).foregroundStyle(Color.ink)
                Text(src.license).font(.caption).foregroundStyle(Color.inkSub)
                Text(src.attribution).font(.subheadline).foregroundStyle(Color.ink)
                if let url = src.url, let u = URL(string: url) {
                    Link(url, destination: u).font(.caption).foregroundStyle(Color.moss)
                }
            }
            .padding(.vertical, 2)
            .listRowBackground(Color.card)
        }
        .scrollContentBackground(.hidden)
        .paperBackground()
        .navigationTitle("数据来源与许可")
    }
}

struct FeedbackView: View {
    @State private var type = "suggestion"
    @State private var speciesId = ""
    @State private var message = ""
    @State private var sending = false
    @State private var result: String?

    private let types = [
        ("correction", "数据纠错"),
        ("suggestion", "功能建议"),
        ("bug", "故障报告"),
        ("other", "其他"),
    ]

    var body: some View {
        Form {
            Picker("类型", selection: $type) {
                ForEach(types, id: \.0) { Text(LocalizedStringKey($0.1)).tag($0.0) }
            }
            TextField("相关物种 id（可选，如 Parus_major）", text: $speciesId)
                .autocorrectionDisabled()
            Section("内容") {
                TextEditor(text: $message)
                    .frame(minHeight: 120)
            }
            if let result {
                Text(result).font(.subheadline).foregroundStyle(.secondary)
            }
            Button {
                Task { await submit() }
            } label: {
                sending ? Text("发送中…") : Text("提交")
            }
            .disabled(sending || message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .navigationTitle("反馈与纠错")
    }

    private func submit() async {
        sending = true
        defer { sending = false }
        do {
            try await BirdsAPI.sendFeedback(type: type, speciesId: speciesId, message: message)
            result = String(localized: "已收到，谢谢你帮图鉴变得更准。")
            message = ""
        } catch {
            result = String(localized: "发送失败，检查一下网络再试试。")
        }
    }
}
