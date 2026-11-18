import SwiftUI

/// Tab 2 图鉴 (spec 02 §3.2/§2b): taxonomy browser (order/family sidebar +
/// 2-column species grid) with a suggestion-style search state.
struct GuideView: View {
    let db: BirdDatabase
    @State private var orders: [TaxonGroup] = []
    @State private var selectedOrder: TaxonGroup?
    @State private var families: [TaxonGroup] = []
    @State private var selectedFamily: TaxonGroup?
    @State private var species: [SpeciesSummary] = []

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
            .navigationTitle("图鉴")
            .navigationDestination(for: String.self) { id in
                SpeciesDetailView(db: db, speciesId: id)
            }
        }
        .onAppear {
            if orders.isEmpty { bootstrap() }
            recents = UserDefaults.standard.stringArray(forKey: recentsKey) ?? []
        }
        .onReceive(NotificationCenter.default.publisher(for: .switchToGuideSearch)) { _ in
            searchActive = true
        }
    }

    // MARK: - Browser

    private var browserView: some View {
        VStack(spacing: 0) {
            searchEntryBar
            HStack(alignment: .top, spacing: 0) {
                sidebar
                Divider().background(Color.hairline)
                grid
            }
        }
    }

    private var searchEntryBar: some View {
        Button {
            searchActive = true
            searchFocused = true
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
        .padding(12)
    }

    private var sidebar: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(orders) { order in
                    Button {
                        select(order: order)
                    } label: {
                        HStack(spacing: 0) {
                            Rectangle()
                                .fill(selectedOrder?.id == order.id ? Color.moss : Color.clear)
                                .frame(width: 3)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(order.displayName)
                                    .font(.system(size: 13, weight: selectedOrder?.id == order.id ? .semibold : .regular))
                                    .foregroundStyle(selectedOrder?.id == order.id ? Color.moss : Color.ink)
                                    .lineLimit(2)
                                Text("\(order.count)")
                                    .font(.caption2)
                                    .foregroundStyle(Color.inkSub)
                            }
                            .padding(.vertical, 8)
                            .padding(.horizontal, 6)
                            Spacer(minLength: 0)
                        }
                    }
                    .buttonStyle(.plain)
                    if selectedOrder?.id == order.id {
                        ForEach(families) { family in
                            Button {
                                select(family: family)
                            } label: {
                                HStack(spacing: 0) {
                                    Rectangle()
                                        .fill(selectedFamily?.id == family.id ? Color.ochre : Color.clear)
                                        .frame(width: 3)
                                    Text(family.displayName)
                                        .font(.system(size: 12, weight: selectedFamily?.id == family.id ? .semibold : .regular))
                                        .foregroundStyle(selectedFamily?.id == family.id ? Color.ink : Color.inkSub)
                                        .lineLimit(2)
                                        .padding(.vertical, 6)
                                        .padding(.horizontal, 6)
                                    Spacer(minLength: 0)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
        .frame(width: 96)
    }

    private var grid: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                if let family = selectedFamily {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(family.displayName)
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(Color.ink)
                        Text(family.nameEn)
                            .font(.caption)
                            .foregroundStyle(Color.inkSub)
                        Spacer()
                        Text("\(family.count) 种")
                            .font(.caption)
                            .foregroundStyle(Color.inkSub)
                    }
                }
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(species) { sp in
                        NavigationLink {
                            SpeciesDetailView(db: db, speciesId: sp.id)
                        } label: {
                            SpeciesGridCard(species: sp)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(12)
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
                .font(.subheadline)
                .padding(.horizontal, 12)
                .frame(height: 40)
                .background(Color.searchFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                Button("取消") {
                    searchActive = false
                    query = ""
                }
                .foregroundStyle(Color.moss)
            }
            .padding(12)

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
                    FlowChips(items: ["雀科", "鹟科", "柳莺科", "鸦科", "鸭科", "鸽科", "杜鹃科", "啄木鸟科"]) { name in
                        jumpToFamily(named: name)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16)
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
                                .background(Color.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                }
            }
        }
    }

    // MARK: - Selection / data

    private func bootstrap() {
        orders = db.orderGroups()
        let first = orders.first { $0.nameEn == "Passeriformes" } ?? orders.first
        if let first { select(order: first) }
    }

    private func select(order: TaxonGroup) {
        selectedOrder = order
        families = db.familyGroups(orderEn: order.nameEn)
        if let fam = families.first { select(family: fam) }
    }

    private func select(family: TaxonGroup) {
        selectedFamily = family
        species = db.species(inFamily: family.nameEn)
    }

    private func jumpToFamily(named zhName: String) {
        for order in orders {
            let fams = db.familyGroups(orderEn: order.nameEn)
            if let fam = fams.first(where: { $0.nameZh == zhName }) {
                selectedOrder = order
                families = fams
                select(family: fam)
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
