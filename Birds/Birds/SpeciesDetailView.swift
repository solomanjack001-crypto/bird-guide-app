import SwiftUI

/// Bird species detail (spec 02 §3.3): paper header with sticker, Avonet
/// data chips, collapsible range, ID notes, top recordings with inline
/// playback, and an always-visible license footer.
struct SpeciesDetailView: View {
    let db: BirdDatabase
    let speciesId: String
    @EnvironmentObject var favorites: FavoritesStore
    @State private var detail: SpeciesDetail?
    @State private var rangeExpanded = false

    var body: some View {
        Group {
            if let d = detail {
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        header(d)
                        dataChips(d)
                        if let note = d.note { noteSection(note) }
                        rangeSection(d)
                        callsSection(d)
                        if !d.calls.isEmpty { licenseInfoSection(d) }
                        licenseFooter(d)
                    }
                    .padding(16)
                }
            } else {
                ProgressView()
            }
        }
        .paperBackground()
        .navigationTitle(detail?.summary.displayName ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { if detail == nil { detail = db.detail(for: speciesId) } }
    }

    // MARK: - Header

    private func header(_ d: SpeciesDetail) -> some View {
        ZStack(alignment: .topTrailing) {
            VStack(alignment: .leading, spacing: 8) {
                StickerView(urlString: d.stickerURL, size: 128)
                    .frame(maxWidth: .infinity)
                Text(d.summary.displayName)
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(Color.ink)
                Text("\(d.summary.scientificName) · \(d.summary.nameEn)")
                    .font(.body)
                    .italic()
                    .foregroundStyle(Color.inkSub)
                HStack(spacing: 6) {
                    Badge(text: "\(d.orderZh ?? d.orderEn) · \(d.familyZh ?? d.familyEn)",
                          fill: Color.searchFill, foreground: Color.ink)
                    if let iucn = d.iucn {
                        Badge(text: iucnLabel(iucn), fill: Color.iucn(iucn))
                    }
                    if let cp = d.chinaProtection {
                        Badge(text: "国家\(cp)级保护", fill: Color.mossTint, foreground: Color.mossDeep)
                    }
                    if let cites = d.cites {
                        Badge(text: "CITES \(cites)", fill: Color.mossTint, foreground: Color.mossDeep)
                    }
                }
                Text("插图 © huashu-bird-sticker（花叔），CC BY 4.0")
                    .font(.caption2)
                    .foregroundStyle(Color.inkSub)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 8)

            Button {
                favorites.toggle(speciesId)
            } label: {
                Image(systemName: favorites.contains(speciesId) ? "heart.fill" : "heart")
                    .font(.system(size: 19))
                    .foregroundStyle(Color.ochre)
                    .frame(width: 44, height: 44)
                    .background(Color.dyn(0x3A3F3A, 0x2A2F2A),
                                in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Avonet chips

    private func dataChips(_ d: SpeciesDetail) -> some View {
        let chips: [(icon: String, value: String, label: String)] = [
            d.massG.map { ("scalemass", $0 >= 1000 ? String(format: "%.1f kg", $0 / 1000) : String(format: "%.0f g", $0), "体重") },
            d.wingMM.map { ("ruler", String(format: "%.0f mm", $0), "翅长") },
            d.tailMM.map { ("ruler", String(format: "%.0f mm", $0), "尾长") },
            d.tarsusMM.map { ("ruler", String(format: "%.0f mm", $0), "跗跖") },
        ].compactMap { $0 }
        return Group {
            if !chips.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(Array(chips.enumerated()), id: \.offset) { _, chip in
                            VStack(spacing: 3) {
                                Image(systemName: chip.icon)
                                    .font(.system(size: 15))
                                    .foregroundStyle(Color.moss)
                                Text(chip.value)
                                    .font(.system(size: 15, weight: .semibold).monospacedDigit())
                                    .foregroundStyle(Color.ink)
                                Text(chip.label)
                                    .font(.caption2)
                                    .foregroundStyle(Color.inkSub)
                            }
                            .frame(width: 80)
                            .padding(.vertical, 10)
                            .background(Color.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        if let habitat = d.habitat {
                            chipText(title: habitat, label: "栖息地")
                        }
                        if let migration = d.migration {
                            chipText(title: migration, label: "迁徙")
                        }
                        if let niche = d.trophicNiche {
                            chipText(title: niche, label: "食性")
                        }
                    }
                }
            }
        }
    }

    private func chipText(title: String, label: String) -> some View {
        VStack(spacing: 3) {
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color.ink)
                .lineLimit(1)
            Text(label)
                .font(.caption2)
                .foregroundStyle(Color.inkSub)
        }
        .frame(minWidth: 80)
        .padding(.vertical, 10)
        .padding(.horizontal, 8)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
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

    private func rangeSection(_ d: SpeciesDetail) -> some View {
        Group {
            if let range = d.rangeZh ?? d.rangeText {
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

    // MARK: - Calls

    private func callsSection(_ d: SpeciesDetail) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                SectionTitle(text: "叫声录音")
                if d.callCount > 0, (d.xcCount ?? 0) <= d.callCount {
                    Text("\(d.callCount) 条")
                        .font(.caption)
                        .foregroundStyle(Color.inkSub)
                }
                Spacer()
                if (d.xcCount ?? d.callCount) > d.calls.count {
                    NavigationLink {
                        RecordingsView(db: db, speciesId: speciesId, speciesName: d.summary.displayName,
                                       stickerURL: d.stickerURL)
                    } label: {
                        Text("查看全部")
                            .font(.subheadline)
                            .foregroundStyle(Color.moss)
                    }
                }
            }
            if let xc = d.xcCount, xc > d.callCount {
                Text("xeno-canto 共收录 \(xc.formatted()) 条 · 精选 \(d.callCount) 条可直接播放")
                    .font(.caption)
                    .foregroundStyle(Color.inkSub)
            }
            if d.calls.isEmpty {
                noCallsCard(d)
            } else {
                ForEach(d.calls) { call in
                    CallRow(call: call, speciesName: d.summary.displayName, stickerURL: d.stickerURL)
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
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    // MARK: - Per-recording license card (prototype v2 许可信息）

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
            .padding(12)
            .background(Color.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    /// 「录音 #XC7499 · CC BY-NC-ND 2.5 · 记录者 ©X（Brazil，2006-09-23）」
    private func fullLicenseLine(_ call: BirdCall) -> String {
        var line = call.licenseLine
        var extras: [String] = []
        if let country = call.country, !country.isEmpty { extras.append(country) }
        if let date = call.recordedDate, !date.isEmpty { extras.append(date) }
        if !extras.isEmpty {
            line += "（\(extras.joined(separator: "，"))）"
        }
        return line
    }

    // MARK: - License footer (always visible, spec §5.3)

    private func licenseFooter(_ d: SpeciesDetail) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Divider().background(Color.hairline)
            Text("数据与许可")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.inkSub)
            Text("分类与分布：AviList v2026（CC BY 4.0）；形态生态：AVONET（CC BY 4.0）；中文名：IOC v15.2（CC BY 3.0）；贴纸插图：huashu-bird-sticker ©花叔（CC BY 4.0）；录音：xeno-canto / iNaturalist 录音者，许可见每条录音标注。")
                .font(.caption2)
                .foregroundStyle(Color.inkSub)
        }
        .padding(.top, 4)
    }
}
