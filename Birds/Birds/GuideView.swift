import Kingfisher
import SwiftUI

/// Tab 2 图鉴 (sidebar redesign, 2026-11-20, per 泉's spec mock):
/// header + inline search over a two-column browser — a 106pt left
/// rail lists all 45 orders (independently scrollable, selection
/// always visible), the right pane shows the selected order's family
/// cards, which expand inline to species rows. Typing in the search
/// field swaps the right pane to cross-order 目/科/种 results.
struct GuideView: View {
    let db: BirdDatabase
    @EnvironmentObject var ownStickers: OwnStickerStore
    @EnvironmentObject var lifeList: LifeListStore
    @State private var orders: [TaxonGroup] = []
    @State private var selectedOrder: TaxonGroup?
    @State private var families: [TaxonGroup] = []
    @State private var expandedFamily: String?
    @State private var familySpecies: [String: [SpeciesSummary]] = [:]
    @State private var allFamilies: [(order: TaxonGroup, family: TaxonGroup)] = []
    @State private var query = ""
    @State private var railScrolled = false
    @State private var railScrollTarget: String?
    @State private var path = NavigationPath()
    @FocusState private var searchFocused: Bool

    private var trimmedQuery: String { query.trimmingCharacters(in: .whitespaces) }
    private var searching: Bool { !trimmedQuery.isEmpty }

    var body: some View {
        NavigationStack(path: $path) {
            VStack(spacing: 0) {
                header
                Rectangle().fill(Color.hairline).frame(height: 1)
                GeometryReader { geo in
                    HStack(spacing: 0) {
                        rail(width: LayoutMetrics.railWidth(forWidth: geo.size.width))
                        mainPane
                    }
                }
            }
            .paperBackground()
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: String.self) { id in
                SpeciesDetailView(db: db, speciesId: id)
            }
        }
        .onAppear {
            if orders.isEmpty {
                orders = db.orderGroups()
                if let first = orders.first { select(order: first) }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .switchToGuideSearch)) { _ in
            searchFocused = true
        }
        .onChange(of: query) { _, new in
            if !new.trimmingCharacters(in: .whitespaces).isEmpty { loadAllFamilies() }
        }
    }

    // MARK: - Header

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
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Color.inkSub)
                TextField("全库搜索：中文名 / 学名 / 科目", text: $query)
                    .focused($searchFocused)
                    .submitLabel(.search)
                    .foregroundStyle(Color.ink)
                if !query.isEmpty {
                    Button { query = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(Color.inkSub)
                    }
                    .buttonStyle(.plain)
                }
            }
            .font(.system(size: 14))
            .padding(.horizontal, 16)
            .frame(height: 44)
            .glassCard(radius: 22)
            .padding(.top, 16)
            .padding(.bottom, 12)
        }
        .padding(.horizontal, 24)
    }

    // MARK: - Order rail

    private func rail(width: CGFloat) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                Text("鸟类目")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(Color.inkSub)
                Text("\(orders.count)")
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundStyle(Color.moss)
            }
            .frame(height: 34)
            Rectangle().fill(Color.hairline).frame(height: 1)
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(orders) { order in
                            railItem(order).id(order.id)
                        }
                    }
                    .padding(.vertical, 6)
                    .background {
                        GeometryReader { geo in
                            Color.clear.preference(
                                key: RailOffsetKey.self,
                                value: geo.frame(in: .named("guideRail")).minY)
                        }
                    }
                }
                .coordinateSpace(name: "guideRail")
                .onPreferenceChange(RailOffsetKey.self) { y in
                    let scrolled = y < -12
                    if scrolled != railScrolled { railScrolled = scrolled }
                }
                .onChange(of: railScrollTarget) { _, target in
                    if let target {
                        withAnimation { proxy.scrollTo(target, anchor: .center) }
                        railScrollTarget = nil
                    }
                }
            }
            Text("上下滑动查看全部 \(orders.count) 目")
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(Color.inkSub)
                .frame(height: 26)
                .opacity(railScrolled ? 0 : 1)
                .animation(.easeOut(duration: 0.3), value: railScrolled)
        }
        .frame(width: width)
        .background(Color.sideRail)
    }

    private func railItem(_ order: TaxonGroup) -> some View {
        let selected = selectedOrder?.id == order.id
        return Button {
            select(order: order)
        } label: {
            HStack(spacing: 0) {
                Rectangle()
                    .fill(selected ? Color.moss : Color.clear)
                    .frame(width: 3)
                    .padding(.vertical, 9)
                VStack(alignment: .leading, spacing: 3) {
                    Text(order.displayName)
                        .font(.system(size: 12, weight: selected ? .bold : .semibold))
                        .foregroundStyle(selected ? Color.mossDeep : Color.ink.opacity(0.75))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text("\(order.count) 种")
                        .font(.system(size: 10, weight: selected ? .bold : .regular))
                        .foregroundStyle(selected ? Color.moss : Color.inkSub)
                }
                .padding(.leading, 8)
                Spacer(minLength: 0)
            }
            .frame(minHeight: 54)
            .background {
                if selected {
                    UnevenRoundedRectangle(
                        topLeadingRadius: 0, bottomLeadingRadius: 0,
                        bottomTrailingRadius: 12, topTrailingRadius: 12)
                        .fill(Color.paperTop)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Main pane

    private var mainPane: some View {
        VStack(spacing: 0) {
            cap
            ScrollView {
                LazyVStack(spacing: 10) {
                    if searching {
                        searchResults
                    } else {
                        ForEach(families) { family in
                            familyCard(family)
                        }
                        if let order = selectedOrder {
                            Text("本目共 \(families.count) 科 · \(order.count) 种，已全部列出")
                                .font(.system(size: 10.5))
                                .foregroundStyle(Color.inkSub)
                                .frame(maxWidth: .infinity)
                                .padding(.top, 3)
                        }
                    }
                }
                .padding(.horizontal, 13)
                .padding(.top, 13)
                .padding(.bottom, 22)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var cap: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(searching ? String(localized: "搜索结果") : (selectedOrder?.displayName ?? ""))
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Color.ink)
                    .lineLimit(1)
                Spacer(minLength: 0)
                if searching {
                    Text("\(hits.count) 条")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(Color.moss)
                } else if let order = selectedOrder {
                    Text("\(families.count) 科 · \(order.count) 种")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(Color.moss)
                }
            }
            Text(searching ? trimmedQuery : capSubline)
                .font(.system(size: 10))
                .foregroundStyle(Color.inkSub)
                .lineLimit(1)
        }
        .padding(.horizontal, 15)
        .padding(.top, 13)
        .padding(.bottom, 11)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Color.hairline).frame(height: 1)
        }
    }

    /// The order's other name: Latin under a Chinese heading, Chinese
    /// under a Latin heading.
    private var capSubline: String {
        guard let order = selectedOrder else { return "" }
        return order.displayName == order.nameEn ? (order.nameZh ?? "") : order.nameEn
    }

    // MARK: - Family cards

    private func familyCard(_ family: TaxonGroup) -> some View {
        let expanded = expandedFamily == family.nameEn
        let list = familySpecies[family.nameEn] ?? []
        let shown = Array(list.prefix(50))
        return VStack(spacing: 0) {
            Button {
                toggle(family)
            } label: {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(family.displayName)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(Color.ink)
                            .lineLimit(1)
                        HStack(spacing: 4) {
                            Text(family.nameEn)
                            Text("·")
                            Text("\(family.count) 种")
                        }
                        .font(.system(size: 10.5))
                        .foregroundStyle(Color.inkSub)
                        .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    Text("\(family.count)")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(Color.moss)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Color.mossTint, in: Capsule())
                    Image(systemName: "chevron.down")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color.inkSub)
                        .rotationEffect(.degrees(expanded ? 180 : 0))
                }
                .padding(.horizontal, 13)
                .padding(.vertical, 12)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if expanded {
                Rectangle().fill(Color.hairline).frame(height: 1)
                VStack(spacing: 0) {
                    ForEach(shown) { sp in
                        speciesRow(sp)
                    }
                    if list.count > shown.count {
                        NavigationLink {
                            FamilySpeciesPage(db: db, family: family)
                        } label: {
                            Text("还有 \(family.count - shown.count) 种 · 查看全部")
                                .font(.system(size: 10.5))
                                .foregroundStyle(Color.inkSub)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 13)
                                .padding(.vertical, 10)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 4)
            }
        }
        .background(Color.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.hairline, lineWidth: 1)
        }
        .shadow(color: Color.glassShadow, radius: 8, x: 0, y: 3)
    }

    private func speciesRow(_ sp: SpeciesSummary) -> some View {
        Button {
            path.append(sp.id)
        } label: {
            HStack(spacing: 9) {
                StickerView(urlString: sp.displayImageURL(own: ownStickers), size: 38)
                    .overlay(alignment: .bottomTrailing) {
                        if lifeList.contains(sp.id) {
                            Image(systemName: "checkmark.circle.fill")
                                .symbolRenderingMode(.palette)
                                .foregroundStyle(.white, Color.moss)
                                .font(.system(size: 13))
                                .offset(x: 2, y: 2)
                        }
                    }
                VStack(alignment: .leading, spacing: 2) {
                    Text(sp.displayName)
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundStyle(Color.ink)
                        .lineLimit(1)
                    Text(sp.scientificName)
                        .font(.system(size: 10))
                        .italic()
                        .foregroundStyle(Color.inkSub)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                if sp.displayCallCount > 0 {
                    Text("\(sp.displayCallCount) 条录音")
                        .font(.system(size: 9.5))
                        .foregroundStyle(Color.inkSub)
                }
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Search

    private enum GuideHit: Identifiable {
        case order(TaxonGroup)
        case family(order: TaxonGroup, family: TaxonGroup)
        case species(SpeciesSummary)

        var id: String {
            switch self {
            case .order(let o): return "o:" + o.id
            case .family(_, let f): return "f:" + f.id
            case .species(let s): return "s:" + s.id
            }
        }
    }

    private var hits: [GuideHit] {
        let q = trimmedQuery.lowercased()
        guard !q.isEmpty else { return [] }
        var out: [GuideHit] = []
        for order in orders where taxonMatches(order, q) {
            out.append(.order(order))
        }
        for pair in allFamilies where taxonMatches(pair.family, q) {
            out.append(.family(order: pair.order, family: pair.family))
        }
        for sp in db.search(trimmedQuery, limit: 40) {
            out.append(.species(sp))
        }
        return out
    }

    private func taxonMatches(_ taxon: TaxonGroup, _ q: String) -> Bool {
        taxon.nameEn.lowercased().contains(q)
            || (taxon.nameZh?.contains(q) ?? false)
            || taxon.displayName.lowercased().contains(q)
    }

    @ViewBuilder
    private var searchResults: some View {
        if hits.isEmpty {
            VStack(spacing: 10) {
                Image(systemName: "bird")
                    .font(.system(size: 36))
                    .foregroundStyle(Color.inkSub)
                Text("没有找到「\(trimmedQuery)」")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Color.ink)
                Text("试试中文名、学名或拼音首字母")
                    .font(.system(size: 12))
                    .foregroundStyle(Color.inkSub)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 40)
        } else {
            Text("匹配中文名 / 学名 / 科目，点结果可跳到对应目")
                .font(.system(size: 11))
                .foregroundStyle(Color.inkSub)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 2)
            ForEach(hits) { hit in
                hitRow(hit)
            }
        }
    }

    private func countSpeciesText(_ n: Int) -> String {
        String(format: NSLocalizedString("%lld 种", comment: ""), n)
    }

    private func hitRow(_ hit: GuideHit) -> some View {
        Group {
            switch hit {
            case .order(let order):
                Button {
                    query = ""
                    select(order: order, scrollRail: true)
                } label: {
                    hitContent(tagKey: "tag.order", title: order.displayName,
                               sub: order.nameEn, sticker: nil, useImage: false)
                }
                .buttonStyle(.plain)
            case .family(let order, let family):
                Button {
                    query = ""
                    select(order: order, expandFamily: family.nameEn, scrollRail: true)
                } label: {
                    hitContent(tagKey: "tag.family", title: family.displayName,
                               sub: "\(family.nameEn) · \(countSpeciesText(family.count))",
                               sticker: nil, useImage: false)
                }
                .buttonStyle(.plain)
            case .species(let sp):
                Button {
                    path.append(sp.id)
                } label: {
                    hitContent(tagKey: "tag.species", title: sp.displayName,
                               sub: sp.scientificName, sticker: sp.displayImageURL(own: ownStickers),
                               useImage: true, seen: lifeList.contains(sp.id))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func hitContent(tagKey: String, title: String, sub: String, sticker: String?, useImage: Bool, seen: Bool = false) -> some View {
        HStack(spacing: 9) {
            if useImage {
                // Species hit: the display-chain image; a nil URL
                // (no own sticker, no photo) renders the silhouette
                // placeholder inside StickerView.
                StickerView(urlString: sticker, size: 38)
                    .overlay(alignment: .bottomTrailing) {
                        if seen {
                            Image(systemName: "checkmark.circle.fill")
                                .symbolRenderingMode(.palette)
                                .foregroundStyle(.white, Color.moss)
                                .font(.system(size: 13))
                                .offset(x: 2, y: 2)
                        }
                    }
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.mossTint)
                    Text(NSLocalizedString(tagKey, comment: ""))
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Color.mossDeep)
                }
                .frame(width: 38, height: 38)
            }
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Text(NSLocalizedString(tagKey, comment: ""))
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(Color.moss)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(Color.mossTint, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                    Text(title)
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundStyle(Color.ink)
                        .lineLimit(1)
                }
                Text(sub)
                    .font(.system(size: 10))
                    .italic()
                    .foregroundStyle(Color.inkSub)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.hairline, lineWidth: 1)
        }
        .contentShape(Rectangle())
    }

    // MARK: - Selection / data

    private func select(order: TaxonGroup, expandFamily: String? = nil, scrollRail: Bool = false) {
        selectedOrder = order
        families = db.familyGroups(orderEn: order.nameEn)
        familySpecies = [:]
        expandedFamily = expandFamily ?? families.first?.nameEn
        if let expandedFamily { loadSpecies(familyEn: expandedFamily) }
        if scrollRail { railScrollTarget = order.id }
    }

    private func toggle(_ family: TaxonGroup) {
        if expandedFamily == family.nameEn {
            expandedFamily = nil
        } else {
            expandedFamily = family.nameEn
            loadSpecies(familyEn: family.nameEn)
        }
    }

    private func loadSpecies(familyEn: String) {
        if familySpecies[familyEn] == nil {
            let list = db.species(inFamily: familyEn)
            familySpecies[familyEn] = list
            // Proactively warm the image cache for this family (泉
            // 2026-11-20): switching category should not leave rows
            // blank while their images trickle in one by one. Only
            // own-sticker thumbnails are prefetched — they are the
            // small files; photos load on demand as rows appear.
            let urls = list.prefix(60).compactMap { sp -> URL? in
                guard let u = sp.displayImageURL(own: ownStickers),
                      u.contains("/own-stickers/") else { return nil }
                return URL(string: u.replacingOccurrences(
                    of: "/birds/own-stickers/", with: "/birds/own-stickers-thumb/"))
            }
            if !urls.isEmpty {
                ImagePrefetcher(urls: urls).start()
            }
        }
    }

    private func loadAllFamilies() {
        guard allFamilies.isEmpty, !orders.isEmpty else { return }
        var out: [(order: TaxonGroup, family: TaxonGroup)] = []
        for order in orders {
            for family in db.familyGroups(orderEn: order.nameEn) {
                out.append((order: order, family: family))
            }
        }
        allFamilies = out
    }
}

private struct RailOffsetKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}
