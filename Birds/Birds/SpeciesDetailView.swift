import Kingfisher
import SwiftUI

/// Bird species detail （晨雾青谷， 方案 A): floating back / favorite
/// buttons, glass gallery card (carousel of real photos, with our
/// own sticker as the final slide when we have redrawn the species;
/// a single chain preview image otherwise) with name + tags +
/// per-photo credit inside, AVONET
/// 4-grid, ID notes, range, recordings with
/// in-row playback, and always-visible license info.
struct SpeciesDetailView: View {
    let db: BirdDatabase
    let speciesId: String
    @EnvironmentObject var favorites: FavoritesStore
    @EnvironmentObject var audio: AudioPlayer
    @EnvironmentObject var entitlement: EntitlementStore
    @EnvironmentObject var ownStickers: OwnStickerStore
    @Environment(\.dismiss) private var dismiss
    @State private var detail: SpeciesDetail?
    @State private var rangeExpanded = false
    @State private var showAllSubspecies = false
    @State private var photoIndex = 0
    @State private var galleryTouched = false
    @State private var showViewer = false
    @State private var showPaywall = false

    /// Paywall gate （泉 2026-11-22): species outside the free
    /// tier keep their photo set + recordings locked until the
    /// full version is bought; a single preview image (display
    /// chain: own sticker → first photo → silhouette) and all
    /// text data stay open.
    private var isLocked: Bool {
        !FreeTier.isFree(speciesId) && !entitlement.unlocked
    }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            Group {
                if let d = detail {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 20) {
                            galleryCard(d)
                            if isLocked { lockedCard }
                            avonetGrid(d)
                            morphGrid(d)
                            // The ID notes exist only in Chinese
                            // (notes_zh); other languages skip the
                            // section instead of showing Chinese text.
                            if let note = d.note, AppLanguage.isChinese { noteSection(note) }
                            ecoSection(d)
                            rangeSection(d)
                            subspeciesSection(d)
                            // Locked: the whole calls section is
                            // replaced by the lock card — no rows,
                            // no recordings link, no playback entry.
                            if isLocked {
                                lockedCard
                            } else {
                                callsSection(d)
                            }
                            if !d.calls.isEmpty { licenseInfoSection(d) }
                            licenseFooter(d)
                        }
                        .padding(.horizontal, 24)
                        .padding(.bottom, 24)
                    }
                } else {
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .paperBackground()
        .sheet(isPresented: $showPaywall) { PaywallView() }
        .toolbar(.hidden, for: .navigationBar)
        // Immersive detail （泉 2026-11-20): no bottom tab bar here.
        .toolbar(.hidden, for: .tabBar)
        .onAppear { activate(speciesId) }
        .onChange(of: speciesId) { _, newId in activate(newId) }
        // Page-scoped playback （泉 2026-11-20): leaving this
        // species page pauses its recording. The photo viewer is
        // a cover over this page, not a page exit — skip then.
        .onDisappear {
            if !showViewer, audio.nowPlaying?.speciesId == speciesId {
                audio.pause()
            }
        }
    }

    /// Load this species' data and proactively warm what the page
    /// (and the recordings page behind it) needs: the full
    /// recording list.
    private func activate(_ id: String) {
        if detail?.summary.id != id {
            detail = db.detail(for: id)
            photoIndex = 0
            galleryTouched = false
            showAllSubspecies = false
        }
        BirdsAPI.prefetchCalls(speciesId: id)
    }

    // MARK: - Floating top bar (mock `.a-nav`)

    private var topBar: some View {
        HStack {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Color.ink)
                    .frame(width: 40, height: 40)
                    .background(Color.glassFill, in: Circle())
                    .overlay(Circle().strokeBorder(Color.glassBorder, lineWidth: 1.5))
                    .shadow(color: Color.glassShadow, radius: 8, y: 3)
            }
            .buttonStyle(.plain)
            Spacer()
            Button {
                favorites.toggle(speciesId)
            } label: {
                Image(systemName: favorites.contains(speciesId) ? "heart.fill" : "heart")
                    .font(.system(size: 17))
                    .foregroundStyle(Color.heart)
                    .frame(width: 40, height: 40)
                    .background(Color.glassFill, in: Circle())
                    .overlay(Circle().strokeBorder(Color.glassBorder, lineWidth: 1.5))
                    .shadow(color: Color.glassShadow, radius: 8, y: 3)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
    }

    // MARK: - Gallery card

    private func galleryCard(_ d: SpeciesDetail) -> some View {
        VStack(spacing: 0) {
            galleryMedia(d)
            VStack(spacing: 0) {
                Text(d.summary.displayName)
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(Color.ink)
                Text(d.summary.scientificName)
                    .font(.system(size: 12.5))
                    .italic()
                    .foregroundStyle(Color.inkSub)
                    .padding(.top, 2)
                HStack(spacing: 8) {
                    if let iucn = d.iucn {
                        Text(iucnLabel(iucn))
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Color.iucn(iucn))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 4)
                            .background(Color.iucn(iucn).opacity(0.14), in: Capsule())
                    }
                    Text("\(d.orderDisplay) · \(d.familyDisplay)")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Color.mossDeep)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 4)
                        .background(Color.mossTint, in: Capsule())
                    if let cp = d.chinaProtection {
                        Text(protectionLabel(cp))
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Color.mossDeep)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 4)
                            .background(Color.mossTint, in: Capsule())
                    }
                }
                .padding(.top, 10)
                if !creditLine(d).isEmpty {
                    Text(creditLine(d))
                        .font(.system(size: 10))
                        .foregroundStyle(Color.inkSub.opacity(0.75))
                        .lineLimit(1)
                        .padding(.top, 10)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 20)
        }
        // The photo bleeds flush to the card's top edge; without
        // this clip its square corners poke past the card's
        // rounded rim (泉 2026-11-21). Clipping the content here
        // leaves glassCard's border and shadow — applied after —
        // untouched.
        .clipShape(RoundedRectangle(cornerRadius: 30))
        .glassCard(radius: 30)
    }

    @ViewBuilder
    private func galleryMedia(_ d: SpeciesDetail) -> some View {
        // Locked species never enter the photo carousel: they
        // fall into the single-preview branch below.
        if !d.photos.isEmpty, !isLocked {
            // Slides: the real photos first; our own sticker joins
            // as the final slide only when we have redrawn this
            // species (泉 2026-11-19 for the sticker's place in the
            // carousel; 2026-11-23 for it being ours or absent).
            let ownSticker = d.ownStickerURL(own: ownStickers)
            let slideCount = d.photos.count + (ownSticker != nil ? 1 : 0)
            ZStack {
                TabView(selection: $photoIndex) {
                    ForEach(Array(d.photos.enumerated()), id: \.element.id) { i, photo in
                        Group {
                            if let url = URL(string: photo.url) {
                                KFImage(url)
                                    .placeholder { BirdPlaceholder(seed: url.absoluteString, ratio: 0.70) }
                                    .setProcessor(DownsamplingImageProcessor(
                                        size: CGSize(width: 420, height: 236)))
                                    .fade(duration: 0.2)
                                    .resizable()
                                    .scaledToFill()
                            }
                        }
                        .tag(i)
                    }
                    if let ownSticker {
                        CutoutView(urlString: ownSticker, height: 236)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .tag(d.photos.count)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .frame(height: 236)
                .onChange(of: photoIndex) { _, _ in galleryTouched = true }

                VStack {
                    HStack {
                        Spacer()
                        Text("\(photoIndex + 1) / \(slideCount)")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Color.ink)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Color.white.opacity(0.82), in: Capsule())
                            .padding(14)
                    }
                    Spacer()
                    ZStack {
                        HStack {
                            if !galleryTouched {
                                Text("滑动看更多")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 4)
                                    .background(Color.black.opacity(0.42), in: Capsule())
                                    .padding(.leading, 12)
                            }
                            Spacer()
                        }
                        HStack(spacing: 6) {
                            ForEach(0..<slideCount, id: \.self) { i in
                                Capsule()
                                    .fill(i == photoIndex ? Color.white : Color.white.opacity(0.55))
                                    .frame(width: i == photoIndex ? 18 : 6, height: 6)
                            }
                        }
                    }
                    .padding(.bottom, 12)
                }
                .frame(height: 236)
            }
            .frame(height: 236)
            .clipped()
            .onTapGesture { showViewer = true }
            .fullScreenCover(isPresented: $showViewer) {
                PhotoViewerView(photos: d.photos, stickerURL: ownSticker,
                                startIndex: photoIndex)
            }
        } else {
            // No photos in the pack (or species locked): a single
            // preview image from the display chain — own sticker,
            // else (locked only, in practice) the first photo, else
            // the silhouette. The viewer gets exactly that one
            // image, so a locked species' photo set cannot leak
            // through the full-screen cover either.
            let preview = d.displayImageURL(own: ownStickers)
            CutoutView(urlString: preview, height: 190)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
                .onTapGesture { showViewer = true }
                .fullScreenCover(isPresented: $showViewer) {
                    PhotoViewerView(photos: [], stickerURL: preview,
                                    startIndex: 0)
                }
        }
    }

    private func creditLine(_ d: SpeciesDetail) -> String {
        if isLocked { return "" }
        if !d.photos.isEmpty, d.photos.indices.contains(photoIndex) {
            return d.photos[photoIndex].creditLine
        }
        // Sticker slide carries no credit line (泉 2026-11-20:
        // stickers become our own; photo slides keep their
        // photographer credits above).
        return ""
    }

    /// The datapack stores China's protection class in English
    /// ("Class I" / "Class II"); render it as a proper localized
    /// badge instead of splicing it into a Chinese sentence.
    private func protectionLabel(_ cp: String) -> String {
        switch cp {
        case "Class I": return String(localized: "国家一级保护")
        case "Class II": return String(localized: "国家二级保护")
        default: return cp
        }
    }

    // MARK: - AVONET 4-grid (mock `.a-ava`)

    private func avonetGrid(_ d: SpeciesDetail) -> some View {
        let cells: [(value: String, label: LocalizedStringKey)] = [
            (d.massG.map { $0 >= 1000 ? String(format: "%.1f kg", $0 / 1000) : String(format: "%.0f g", $0) } ?? "—", "体重"),
            (d.wingMM.map { String(format: "%.0f mm", $0) } ?? "—", "翼长"),
            (habitatLabel(d.habitat) ?? "—", "栖息地"),
            (migrationLabel(d.migration) ?? "—", "迁徙习性"),
        ]
        return HStack(spacing: 8) {
            ForEach(Array(cells.enumerated()), id: \.offset) { _, cell in
                VStack(alignment: .leading, spacing: 2) {
                    Text(cell.value)
                        .font(.system(size: 15, weight: .bold).monospacedDigit())
                        .foregroundStyle(Color.ink)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                    Text(cell.label)
                        .font(.system(size: 10.5))
                        .foregroundStyle(Color.inkSub)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 10)
                .padding(.vertical, 11)
                .frame(minHeight: 74, alignment: .leading)
                .glassCard(radius: 18)
            }
        }
    }

    // MARK: - Morphometrics （形态数据）

    /// Full AVONET measurement set beyond the headline 4-grid:
    /// beak (culmen/width/depth), tail, tarsus, hand-wing index.
    private func morphGrid(_ d: SpeciesDetail) -> some View {
        let rawCells: [(value: String?, label: LocalizedStringKey)] = [
            (d.beakCulmenMM.map { String(format: "%.0f mm", $0) }, "喙长"),
            (d.beakWidthMM.map { String(format: "%.1f mm", $0) }, "喙宽"),
            (d.beakDepthMM.map { String(format: "%.1f mm", $0) }, "喙深"),
            (d.tailMM.map { String(format: "%.0f mm", $0) }, "尾长"),
            (d.tarsusMM.map { String(format: "%.0f mm", $0) }, "跗跖长"),
            (d.handWingIndex.map { String(format: "%.1f", $0) }, "手翼指数"),
        ]
        let cells: [(value: String, label: LocalizedStringKey)] =
            rawCells.compactMap { pair in pair.value.map { (value: $0, label: pair.label) } }
        return Group {
            if cells.count >= 2 {
                VStack(alignment: .leading, spacing: 6) {
                    SectionTitle(text: "形态数据")
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())],
                              spacing: 8) {
                        ForEach(Array(cells.enumerated()), id: \.offset) { _, cell in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(cell.value)
                                    .font(.system(size: 15, weight: .bold).monospacedDigit())
                                    .foregroundStyle(Color.ink)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                                Text(cell.label)
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(Color.inkSub)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 11)
                            .glassCard(radius: 18)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Notes & range

    private func noteSection(_ note: FieldNote) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            SectionTitle(text: "辨识笔记")
            if let impression = note.impression {
                Text(impression).font(.body).foregroundStyle(Color.ink)
            }
            ForEach(note.marks, id: \.self) { mark in
                Label(mark, systemImage: "checkmark.circle")
                    .font(.subheadline)
                    .foregroundStyle(Color.ink)
            }
            if let sexAge = note.sexAge {
                Text(sexAge).font(.subheadline).foregroundStyle(Color.inkSub)
            }
            if let fun = note.funFact {
                Text("冷知识：\(fun)").font(.subheadline).foregroundStyle(Color.ink)
            }
        }
    }

    // MARK: - Eco profile （生态名片）

    /// 科普 card （泉 2026-11-21): a templated intro sentence plus
    /// fact rows — diet, lifestyle, realm-level range and the spread
    /// note (widespread / restricted to one named place). All data
    /// comes from the pack (AVONET traits + AviList range fields);
    /// rows without data are hidden.
    private func ecoSection(_ d: SpeciesDetail) -> some View {
        let rawRows: [(label: LocalizedStringKey, value: String?)] = [
            ("食性", d.dietText),
            ("栖息地", d.habitatText),
            ("生活方式", lifestyleLabel(d.primaryLifestyle)),
            ("活动范围", d.realmText),
            ("分布特点", d.spreadNote),
        ]
        let rows: [(label: LocalizedStringKey, value: String)] =
            rawRows.compactMap { pair in pair.value.map { (label: pair.label, value: $0) } }
        return Group {
            if d.ecoIntro != nil || !rows.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    SectionTitle(text: "生态名片")
                    if let intro = d.ecoIntro {
                        Text(intro).font(.subheadline).foregroundStyle(Color.ink)
                    }
                    ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                        HStack(alignment: .top, spacing: 10) {
                            Text(row.label)
                                .font(.subheadline)
                                .foregroundStyle(Color.inkSub)
                                .frame(minWidth: 60, alignment: .leading)
                            Text(row.value)
                                .font(.subheadline)
                                .foregroundStyle(Color.ink)
                        }
                    }
                }
            }
        }
    }

    private func rangeSection(_ d: SpeciesDetail) -> some View {
        Group {
            if let range = d.rangeDisplay {
                VStack(alignment: .leading, spacing: 6) {
                    Button {
                        withAnimation { rangeExpanded.toggle() }
                    } label: {
                        HStack {
                            SectionTitle(text: "分布")
                            Spacer()
                            Image(systemName: rangeExpanded ? "chevron.up" : "chevron.down")
                                .font(.caption)
                                .foregroundStyle(Color.inkSub)
                        }
                    }
                    .buttonStyle(.plain)
                    if rangeExpanded {
                        Text(range).font(.subheadline).foregroundStyle(Color.ink)
                    } else {
                        Text(range)
                            .font(.subheadline)
                            .foregroundStyle(Color.ink)
                            .lineLimit(2)
                    }
                }
            }
        }
    }

    // MARK: - Subspecies （亚种）

    /// Subspecies list (AviList trinomial + authority + range prose).
    /// Long lists start folded at 8 with a show-all button.
    private func subspeciesSection(_ d: SpeciesDetail) -> some View {
        let all = d.subspecies
        let shown = showAllSubspecies ? all : Array(all.prefix(8))
        return Group {
            if !all.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    SectionTitle(text: "亚种")
                    ForEach(shown) { sub in
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                Text(sub.name)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(Color.ink)
                                if let authority = sub.authority {
                                    Text(authority)
                                        .font(.caption)
                                        .foregroundStyle(Color.inkSub)
                                }
                            }
                            if let range = sub.rangeText {
                                Text(range)
                                    .font(.caption)
                                    .foregroundStyle(Color.inkSub)
                            }
                        }
                    }
                    if all.count > 8, !showAllSubspecies {
                        Button {
                            withAnimation { showAllSubspecies = true }
                        } label: {
                            Text(String(format: String(localized: "查看全部 %lld 个亚种"), all.count))
                                .font(.subheadline)
                                .foregroundStyle(Color.mossDeep)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    // MARK: - Paywall lock card

    /// Shown twice on a locked species page: under the gallery
    /// and in place of the whole calls section.
    private var lockedCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("照片和录音是完整版内容", systemImage: "lock.fill")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color.ink)
            Text("免费版可查看贴纸与基础资料")
                .font(.caption)
                .foregroundStyle(Color.inkSub)
            Button {
                showPaywall = true
            } label: {
                Text("解锁完整版")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(LinearGradient.cta, in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(radius: 20)
    }

    // MARK: - Calls

    private func callsSection(_ d: SpeciesDetail) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                SectionTitle(text: "叫声录音")
                Spacer()
                if d.availableCallCount > d.calls.count {
                    NavigationLink {
                        RecordingsView(db: db, speciesId: speciesId, speciesName: d.summary.displayName,
                                       stickerURL: d.displayImageURL(own: ownStickers))
                    } label: {
                        Text("共 \(d.availableCallCount.formatted()) 条 ›")
                            .font(.system(size: 12))
                            .foregroundStyle(Color.inkSub)
                    }
                } else if d.callCount > 0 {
                    Text("共 \(d.callCount) 条")
                        .font(.system(size: 12))
                        .foregroundStyle(Color.inkSub)
                }
            }
            if d.calls.isEmpty {
                noCallsCard(d)
            } else {
                ForEach(d.calls) { call in
                    CallRow(call: call, speciesName: d.summary.displayName, stickerURL: d.displayImageURL(own: ownStickers))
                }
            }
        }
    }

    private func noCallsCard(_ d: SpeciesDetail) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("暂无收录录音", systemImage: "waveform.slash")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color.ink)
            Text("这个物种在 xeno-canto 上还没有可用的录音。试试同科的其他物种：")
                .font(.caption)
                .foregroundStyle(Color.inkSub)
            ForEach(db.relatedWithCalls(familyEn: d.familyEn, exclude: speciesId)) { rel in
                NavigationLink {
                    SpeciesDetailView(db: db, speciesId: rel.id)
                } label: {
                    SpeciesListRow(species: rel, db: db)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(radius: 20)
    }

    // MARK: - Per-recording license card

    private func licenseInfoSection(_ d: SpeciesDetail) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionTitle(text: "许可信息")
            VStack(alignment: .leading, spacing: 5) {
                ForEach(d.calls) { call in
                    Text(fullLicenseLine(call))
                        .font(.caption)
                        .foregroundStyle(Color.inkSub)
                }
                if d.calls.contains(where: { $0.source == "xeno-canto" }) {
                    Text("音频来源：xeno-canto.org（CC 许可）")
                        .font(.caption)
                        .foregroundStyle(Color.inkSub)
                }
                if d.calls.contains(where: { $0.source == "inaturalist" }) {
                    Text("音频来源：iNaturalist（CC 许可）")
                        .font(.caption)
                        .foregroundStyle(Color.inkSub)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .glassCard(radius: 20)
        }
    }

    /// 「录音 #XC7499 · CC BY-NC-ND 2.5 · 记录者 ©X（Brazil，2006-09-23）」
    private func fullLicenseLine(_ call: BirdCall) -> String {
        var line = call.licenseLine
        var extras: [String] = []
        if let country = call.country, !country.isEmpty { extras.append(country) }
        if let date = call.recordedDate, !date.isEmpty { extras.append(date) }
        if !extras.isEmpty {
            if AppLanguage.isChinese {
                line += "（\(extras.joined(separator: "，"))）"
            } else {
                line += " (\(extras.joined(separator: ", ")))"
            }
        }
        return line
    }

    // MARK: - License footer (always visible)

    private func licenseFooter(_ d: SpeciesDetail) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Divider().background(Color.hairline)
            Text("数据与许可")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.inkSub)
            Text("分类与分布：AviList v2026（CC BY 4.0）；形态生态：AVONET（CC BY 4.0）；中文名：IOC v15.2（CC BY 3.0）；照片：见画廊标注；录音：xeno-canto / iNaturalist 录音者，许可见每条录音标注。")
                .font(.caption2)
                .foregroundStyle(Color.inkSub)
        }
        .padding(.top, 4)
    }
}
