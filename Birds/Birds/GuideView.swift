import SwiftUI

/// Tab 2 图鉴 （晨雾青谷， 方案 A): header + glass search pill, order
/// chips, then family sections with 2-column glass species grids.
/// Search keeps the suggestion-style flow (direct to detail).
struct GuideView: View {
    let db: BirdDatabase
    @State private var orders: [TaxonGroup] = []
    /// nil = 全部 (order overview); otherwise the selected order.
    @State private var selectedOrder: TaxonGroup?
    @State private var families: [TaxonGroup] = []
    @State private var previews: [String: [SpeciesSummary]] = [:]

    @State private var searchActive = false
    @State private var query = ""
    @State private var recents: [String] = []
    @State private var path = NavigationPath()
    @FocusState private var searchFocused: Bool

    private let recentsKey = "recentSearches.v1"

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if searchActive {
                    searchView
                } else {
                    browserView
                }
            }
            .paperBackground()
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: String.self) { id in
                SpeciesDetailView(db: db, speciesId: id)
            }
        }
        .onAppear {
            if orders.isEmpty { orders = db.orderGroups() }
            recents = UserDefaults.standard.stringArray(forKey: recentsKey) ?? []
        }
        .onReceive(NotificationCenter.default.publisher(for: .switchToGuideSearch)) { _ in
            searchActive = true
        }
    }

    // MARK: - Browser

    private var browserView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                orderChips
                if let order = selectedOrder {
                    familySections(order)
                } else {
                    orderOverview
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("45 目 · 249 科 · 11,011 种")
                .font(.system(size: 12, weight: .semibold))
                .tracking(1)
                .foregroundStyle(Color.moss)
                .padding(.top, 14)
            Text("图鉴")
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(Color.ink)
                .padding(.top, 3)
            Button {
                searchActive = true
                searchFocused = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 14, weight: .semibold))
                    Text("全库搜索：中文名 / 学名 / 科目")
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

    private var orderChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip(title: String(localized: "全部"), selected: selectedOrder == nil) {
                    selectedOrder = nil
                    families = []
                    previews = [:]
                }
                ForEach(orders) { order in
                    chip(title: order.displayName, selected: selectedOrder?.id == order.id) {
                        select(order: order)
                    }
                }
            }
            .padding(.vertical, 4)
        }
        .padding(.horizontal, -24)
        .padding(.leading, 24)
        .padding(.top, 14)
    }

    private func chip(title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(selected ? .white : Color.mossDeep)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(selected ? Color.moss : Color.glassFill, in: Capsule())
                .overlay {
                    if !selected {
                        Capsule().strokeBorder(Color.moss.opacity(0.22), lineWidth: 1)
                    }
                }
        }
        .buttonStyle(.plain)
    }

    /// 全部 state: one glass row per order.
    private var orderOverview: some View {
        LazyVStack(spacing: 10) {
            ForEach(orders) { order in
                Button {
                    select(order: order)
                } label: {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(order.displayName)
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(Color.ink)
                            Text(order.nameEn)
                                .font(.caption)
                                .italic()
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
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .glassCard(radius: 16)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.top, 14)
    }

    /// Selected order: family sections, each with a 6-species preview
    /// grid; the section header pushes the full family page.
    private func familySections(_ order: TaxonGroup) -> some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(families) { family in
                NavigationLink {
                    FamilySpeciesPage(db: db, family: family)
                } label: {
                    HStack(alignment: .firstTextBaseline) {
                        Text("\(order.displayName) · \(family.displayName)")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(Color.ink)
                        Spacer()
                        Text("共 \(family.count) 种 ›")
                            .font(.system(size: 12))
                            .foregroundStyle(Color.inkSub)
                    }
                }
                .buttonStyle(.plain)
                .padding(.top, 22)

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    ForEach(previews[family.nameEn] ?? []) { sp in
                        NavigationLink {
                            SpeciesDetailView(db: db, speciesId: sp.id)
                        } label: {
                            SpeciesGridCard(species: sp)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.top, 12)
            }
        }
    }

    // MARK: - Search

    private var searchView: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(Color.inkSub)
                    TextField("搜索中文名 / 学名 / 拼音", text: $query)
                        .focused($searchFocused)
                        .submitLabel(.search)
                    if !query.isEmpty {
                        Button { query = "" } label: {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(Color.inkSub)
                        }
                    }
                }
                .font(.system(size: 14))
                .padding(.horizontal, 16)
                .frame(height: 44)
                .glassCard(radius: 22)
                Button("取消") {
                    searchActive = false
                    query = ""
                }
                .foregroundStyle(Color.mossDeep)
            }
            .padding(.horizontal, 24)
            .padding(.top, 14)

            if query.trimmingCharacters(in: .whitespaces).isEmpty {
                searchHome
            } else {
                suggestions
            }
        }
        .onAppear { searchFocused = true }
    }

    private var searchHome: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if !recents.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("最近搜索").font(.subheadline.weight(.semibold)).foregroundStyle(Color.ink)
                        ForEach(recents, id: \.self) { entry in
                            let parts = entry.split(separator: "\t", maxSplits: 1)
                            if parts.count == 2 {
                                Button {
                                    path.append(String(parts[0]))
                                } label: {
                                    HStack {
                                        Image(systemName: "clock").foregroundStyle(Color.inkSub)
                                        Text(String(parts[1])).foregroundStyle(Color.ink)
                                        Spacer()
                                    }
                                    .padding(.vertical, 6)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text("热门科").font(.subheadline.weight(.semibold)).foregroundStyle(Color.ink)
                    FlowChips(items: Self.hotFamilies.map { AppLanguage.isChinese ? $0.zh : $0.en }) { label in
                        if let fam = Self.hotFamilies.first(where: { $0.zh == label || $0.en == label }) {
                            jumpToFamily(enName: fam.en)
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 24)
            .padding(.top, 12)
        }
    }

    private var suggestions: some View {
        let results = db.search(query, limit: 8)
        return Group {
            if results.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "bird")
                        .font(.system(size: 40))
                        .foregroundStyle(Color.inkSub)
                    Text("没有找到「\(query)」")
                        .font(.headline)
                        .foregroundStyle(Color.ink)
                    Text("试试中文名、学名或拼音首字母")
                        .font(.subheadline)
                        .foregroundStyle(Color.inkSub)
                }
                .padding(.top, 48)
                .frame(maxWidth: .infinity)
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(results) { sp in
                            Button {
                                saveRecent(sp)
                                path.append(sp.id)
                            } label: {
                                HStack(spacing: 12) {
                                    StickerView(urlString: sp.stickerURL, size: 44)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(sp.displayName)
                                            .font(.system(size: 16, weight: .medium))
                                            .foregroundStyle(Color.ink)
                                        Text(sp.scientificName)
                                            .font(.caption)
                                            .italic()
                                            .foregroundStyle(Color.inkSub)
                                    }
                                    Spacer()
                                    if sp.hasCalls {
                                        Image(systemName: "waveform")
                                            .font(.caption)
                                            .foregroundStyle(Color.ochre)
                                    }
                                }
                                .padding(10)
                                .glassCard(radius: 16)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 12)
                }
            }
        }
    }

    // MARK: - Selection / data

    private func select(order: TaxonGroup) {
        selectedOrder = order
        families = db.familyGroups(orderEn: order.nameEn)
        var map: [String: [SpeciesSummary]] = [:]
        for family in families {
            map[family.nameEn] = db.species(inFamily: family.nameEn, limit: 6)
        }
        previews = map
    }

    /// Popular families for the search home. Labels follow the UI
    /// language (Chinese name / Latin family name); the jump matches
    /// on family_en. Note: Columbidae is 鸠鸽科 in the datapack —
    /// the old hardcoded 鸽科 chip never matched anything.
    private static let hotFamilies: [(en: String, zh: String)] = [
        ("Passeridae", "雀科"),
        ("Muscicapidae", "鹟科"),
        ("Phylloscopidae", "柳莺科"),
        ("Corvidae", "鸦科"),
        ("Anatidae", "鸭科"),
        ("Columbidae", "鸠鸽科"),
        ("Cuculidae", "杜鹃科"),
        ("Picidae", "啄木鸟科"),
    ]

    private func jumpToFamily(enName: String) {
        for order in orders {
            let fams = db.familyGroups(orderEn: order.nameEn)
            if fams.contains(where: { $0.nameEn == enName }) {
                select(order: order)
                searchActive = false
                query = ""
                return
            }
        }
    }

    private func saveRecent(_ sp: SpeciesSummary) {
        let entry = "\(sp.id)\t\(sp.displayName)"
        var list = recents.filter { !$0.hasPrefix(sp.id + "\t") }
        list.insert(entry, at: 0)
        recents = Array(list.prefix(5))
        UserDefaults.standard.set(recents, forKey: recentsKey)
    }
}

/// Simple wrapping chips row.
struct FlowChips: View {
    let items: [String]
    let onTap: (String) -> Void

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 76), spacing: 8)], spacing: 8) {
            ForEach(items, id: \.self) { item in
                Button {
                    onTap(item)
                } label: {
                    Text(item)
                        .font(.subheadline)
                        .foregroundStyle(Color.mossDeep)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Color.mossTint, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
    }
}
