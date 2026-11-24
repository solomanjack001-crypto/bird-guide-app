import SwiftUI
import UIKit

/// 见过清单 (Life List, 2026-11-24): the species the user has seen
/// in real life, presented as a sticker collection — thumbnails run
/// sticker-first (own sticker → photo → silhouette), the reverse
/// emphasis of the detail gallery. Purely local data (LifeListStore);
/// marking works for every species, locked or not.
struct LifeListView: View {
    let db: BirdDatabase
    @EnvironmentObject var lifeList: LifeListStore
    @EnvironmentObject var ownStickers: OwnStickerStore
    @Environment(\.dismiss) private var dismiss
    @State private var mode = 0 // 0 = 按时间， 1 = 按分类
    @State private var query = ""
    @State private var editing: LifeListEntry?
    @State private var shareFile: ShareFile?

    private struct ShareFile: Identifiable {
        let id = UUID()
        let url: URL
    }

    var body: some View {
        Group {
            if lifeList.entries.isEmpty {
                emptyState
            } else {
                listContent
            }
        }
        .paperBackground()
        .navigationTitle("见过清单")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            if !lifeList.entries.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        if let url = lifeList.exportFileURL() {
                            shareFile = ShareFile(url: url)
                        }
                    } label: {
                        Label("导出备份", systemImage: "square.and.arrow.up")
                    }
                }
            }
        }
        .sheet(item: $shareFile) { file in
            ActivityShareSheet(url: file.url)
        }
        .sheet(item: $editing) { entry in
            LifeListEditSheet(entry: entry,
                              speciesName: db.summary(for: entry.speciesId)?.displayName ?? entry.speciesId)
        }
    }

    // MARK: - Empty state

    private var emptyState: some View {
        VStack(spacing: 12) {
            BirdPlaceholder(seed: "lifelist", ratio: 0.62)
                .frame(height: 170)
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            Text("还没有记录")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(Color.ink)
                .padding(.top, 6)
            Text("去图鉴找到你见过的第一只鸟，点「见过」把它收进来。")
                .font(.subheadline)
                .foregroundStyle(Color.inkSub)
                .multilineTextAlignment(.center)
            Button {
                dismiss()
                NotificationCenter.default.post(name: .switchToGuideTab, object: nil)
            } label: {
                Text("去图鉴看看")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 11)
                    .background(LinearGradient.cta, in: Capsule())
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
        }
        .padding(.horizontal, 32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - List

    private var listContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                statsHeader
                Picker("排序", selection: $mode) {
                    Text("按时间").tag(0)
                    Text("按分类").tag(1)
                }
                .pickerStyle(.segmented)
                if filtered.isEmpty {
                    Text("没有找到「\(trimmedQuery)」")
                        .font(.subheadline)
                        .foregroundStyle(Color.inkSub)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 24)
                } else if mode == 0 {
                    timeGroups
                } else {
                    taxonomyGroups
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 14)
            .padding(.bottom, 24)
        }
        .searchable(text: $query, prompt: Text("搜索清单里的鸟"))
    }

    private var statsHeader: some View {
        let summaries = lifeList.entries.compactMap { db.summary(for: $0.speciesId) }
        let orderCount = Set(summaries.compactMap(\.orderEn)).count
        let familyCount = Set(summaries.compactMap(\.familyEn)).count
        return HStack(spacing: 8) {
            statCell("\(lifeList.entries.count)", "共见过")
            statCell("\(lifeList.thisYearCount)", "本年新增")
            statCell("\(orderCount)", "目")
            statCell("\(familyCount)", "科")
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

    // MARK: - Filtering

    private var trimmedQuery: String { query.trimmingCharacters(in: .whitespaces) }

    private var filtered: [LifeListEntry] {
        let base = lifeList.sortedByRecency
        let q = trimmedQuery.lowercased()
        guard !q.isEmpty else { return base }
        return base.filter { entry in
            guard let sp = db.summary(for: entry.speciesId) else { return false }
            return sp.displayName.lowercased().contains(q)
                || sp.scientificName.lowercased().contains(q)
                || (sp.nameZh?.contains(trimmedQuery) ?? false)
                || sp.nameEn.lowercased().contains(q)
        }
    }

    // MARK: - Time mode (year-month groups, newest first)

    private var timeGroups: some View {
        let groups = Dictionary(grouping: filtered) { String($0.seenDay.prefix(7)) }
        let keys = groups.keys.sorted(by: >)
        return VStack(alignment: .leading, spacing: 16) {
            ForEach(keys, id: \.self) { key in
                VStack(alignment: .leading, spacing: 8) {
                    Text(monthTitle(key))
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Color.mossDeep)
                    ForEach(groups[key] ?? []) { entry in
                        entryRow(entry)
                    }
                }
            }
        }
    }

    /// "2026-11" → localized "November 2026" / 「2026年11月」.
    private func monthTitle(_ key: String) -> String {
        let parser = DateFormatter()
        parser.locale = Locale(identifier: "en_US_POSIX")
        parser.dateFormat = "yyyy-MM"
        guard let date = parser.date(from: key) else { return key }
        return date.formatted(.dateTime.year().month(.wide))
    }

    // MARK: - Taxonomy mode (order → family)

    private var taxonomyGroups: some View {
        let bySpecies = Dictionary(uniqueKeysWithValues:
            filtered.map { ($0.speciesId, $0) })
        let summaries = filtered.compactMap { db.summary(for: $0.speciesId) }
        let ordersPresent = Set(summaries.compactMap(\.orderEn))
        let familiesPresent = Set(summaries.compactMap(\.familyEn))
        return VStack(alignment: .leading, spacing: 16) {
            ForEach(db.orderGroups().filter { ordersPresent.contains($0.nameEn) }) { order in
                VStack(alignment: .leading, spacing: 8) {
                    Text(order.displayName)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Color.ink)
                    ForEach(db.familyGroups(orderEn: order.nameEn)
                        .filter { familiesPresent.contains($0.nameEn) }) { family in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(family.displayName)
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(Color.mossDeep)
                            ForEach(summaries.filter { $0.familyEn == family.nameEn }) { sp in
                                if let entry = bySpecies[sp.id] {
                                    entryRow(entry)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Row

    private func entryRow(_ entry: LifeListEntry) -> some View {
        let sp = db.summary(for: entry.speciesId)
        return NavigationLink {
            SpeciesDetailView(db: db, speciesId: entry.speciesId)
        } label: {
            HStack(spacing: 12) {
                StickerView(urlString: sp?.displayImageURL(own: ownStickers), size: 48)
                VStack(alignment: .leading, spacing: 2) {
                    Text(sp?.displayName ?? entry.speciesId)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color.ink)
                        .lineLimit(1)
                    Text(sp?.scientificName ?? "")
                        .font(.caption)
                        .italic()
                        .foregroundStyle(Color.inkSub)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                VStack(alignment: .trailing, spacing: 2) {
                    Text(entry.seenDate?.formatted(date: .abbreviated, time: .omitted) ?? entry.seenDay)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color.mossDeep)
                    if let location = entry.location, !location.isEmpty {
                        Text(location)
                            .font(.caption)
                            .foregroundStyle(Color.inkSub)
                            .lineLimit(1)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .glassCard(radius: 16)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onLongPressGesture {
            editing = entry
        }
    }
}

/// Edit one life-list entry: date (today or earlier), optional
/// place and note, plus the destructive un-mark with confirmation.
struct LifeListEditSheet: View {
    let entry: LifeListEntry
    let speciesName: String
    @EnvironmentObject var lifeList: LifeListStore
    @Environment(\.dismiss) private var dismiss
    @State private var date: Date
    @State private var location: String
    @State private var note: String
    @State private var confirmRemove = false

    init(entry: LifeListEntry, speciesName: String) {
        self.entry = entry
        self.speciesName = speciesName
        _date = State(initialValue: entry.seenDate ?? Date())
        _location = State(initialValue: entry.location ?? "")
        _note = State(initialValue: entry.note ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Spacer()
                        VStack(spacing: 2) {
                            Text(speciesName)
                                .font(.headline)
                                .foregroundStyle(Color.ink)
                            Text(entry.speciesId)
                                .font(.caption)
                                .italic()
                                .foregroundStyle(Color.inkSub)
                        }
                        Spacer()
                    }
                }
                .listRowBackground(Color.clear)
                Section {
                    DatePicker("见过日期", selection: $date, in: ...Date(),
                               displayedComponents: .date)
                    TextField("地点（选填）", text: $location)
                    TextField("备注（选填）", text: $note, axis: .vertical)
                        .lineLimit(3...6)
                        .onChange(of: note) { _, new in
                            if new.count > 200 { note = String(new.prefix(200)) }
                        }
                }
                Section {
                    Button("取消标记", role: .destructive) {
                        confirmRemove = true
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .paperBackground()
            .navigationTitle("编辑记录")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                }
            }
            .confirmationDialog("确认取消标记", isPresented: $confirmRemove) {
                Button("确认删除", role: .destructive) {
                    lifeList.remove(speciesId: entry.speciesId)
                    dismiss()
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("将删除这条见过记录，此操作不可撤销")
            }
        }
    }

    private func save() {
        let place = location.trimmingCharacters(in: .whitespacesAndNewlines)
        let memo = note.trimmingCharacters(in: .whitespacesAndNewlines)
        lifeList.update(entry,
                        seenDay: LifeListDay.string(from: date),
                        location: place.isEmpty ? nil : place,
                        note: memo.isEmpty ? nil : memo)
        dismiss()
    }
}

/// System share sheet for the exported backup file.
private struct ActivityShareSheet: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
