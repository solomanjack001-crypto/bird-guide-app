import SwiftUI

/// All recordings of one species (spec 02 §3.4): single-select filter
/// chips, quality/newest sort, 30-per-page loading capped at 200.
///
/// The datapack carries only the top picks per species, so the local
/// picks render instantly and the full list is merged in from the
/// static per-species file on our own server (tangoai.club/birds/
/// calls/) when the network allows. Offline the page simply shows
/// the picks.
struct RecordingsView: View {
    let db: BirdDatabase
    let speciesId: String
    let speciesName: String
    let stickerURL: String?

    @State private var filter: CallFilter = .all
    @State private var sortNewest = false
    @State private var items: [BirdCall] = []
    @State private var total = 0
    @State private var shownCount = 30

    @State private var localAll: [BirdCall] = []
    @State private var remotePool: [BirdCall] = []
    @State private var remoteTotal: Int?
    @State private var remotePages = 1
    @State private var remotePage = 0
    @State private var remoteFailed = false
    @State private var remoteLoading = false

    private let pageSize = 30
    private let displayCap = 200
    /// Remote pages are 500 recordings each; fetching more than this
    /// for one screen is never useful.
    private let remotePageCap = 10

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                chips
                HStack {
                    Text("共 \(total) 条")
                        .font(.caption)
                        .foregroundStyle(Color.inkSub)
                    Spacer()
                    Menu {
                        Button("质量优先") { sortNewest = false; resetAndRebuild() }
                        Button("最新优先") { sortNewest = true; resetAndRebuild() }
                    } label: {
                        Label(sortNewest ? String(localized: "最新优先") : String(localized: "质量优先"),
                              systemImage: "arrow.up.arrow.down")
                            .font(.subheadline)
                            .foregroundStyle(Color.moss)
                    }
                }
                if remoteLoading, remotePage == 0 {
                    HStack(spacing: 8) {
                        ProgressView()
                        Text("正在载入全部录音…")
                            .font(.caption)
                            .foregroundStyle(Color.inkSub)
                    }
                }
                if remoteFailed {
                    Text("网络不可用，仅显示本地精选 \(localAll.count) 条")
                        .font(.caption)
                        .foregroundStyle(Color.inkSub)
                }
                LazyVStack(spacing: 8) {
                    ForEach(items) { call in
                        CallRow(call: call, speciesName: speciesName, stickerURL: stickerURL,
                                showsLicense: true)
                    }
                }
                if hasMore {
                    Button {
                        loadMore()
                    } label: {
                        Text(LocalizedStringKey(remoteLoading ? "载入中…" : "加载更多"))
                            .font(.subheadline)
                            .foregroundStyle(Color.moss)
                            .frame(maxWidth: .infinity, minHeight: 44, maxHeight: 44)
                    }
                    .disabled(remoteLoading)
                }
                if total > displayCap {
                    Text("已显示 \(min(items.count, displayCap))/\(total) 条，可用筛选缩小范围")
                        .font(.caption)
                        .foregroundStyle(Color.inkSub)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(16)
        }
        .paperBackground()
        .navigationTitle("\(speciesName)的录音")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .onAppear { reload() }
    }

    private var chips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(CallFilter.allCases, id: \.self) { f in
                    Button {
                        filter = f
                        resetAndRebuild()
                    } label: {
                        Text(LocalizedStringKey(f.rawValue))
                            .font(.subheadline)
                            .foregroundStyle(filter == f ? .white : Color.mossDeep)
                            .padding(.horizontal, 14)
                            .frame(height: 36)
                            .background(filter == f ? Color.moss : Color.mossTint, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - Data

    private func reload() {
        localAll = db.calls(for: speciesId, filter: .all,
                            sort: .qualityFirst, limit: 500, offset: 0)
        shownCount = pageSize
        rebuild()
        if remotePage == 0, !remoteLoading {
            Task { await fetchRemote(page: 1) }
        }
    }

    private func resetAndRebuild() {
        shownCount = pageSize
        rebuild()
    }

    private func rebuild() {
        let merged = mergedFiltered()
        total = filter == .all ? (remoteTotal ?? merged.count) : merged.count
        items = Array(merged.prefix(shownCount))
    }

    private func mergedFiltered() -> [BirdCall] {
        let localIds = Set(localAll.map(\.sourceRecordingId))
        let pool = localAll + remotePool.filter { !localIds.contains($0.sourceRecordingId) }
        return pool
            .filter { matches($0, filter) }
            .sorted(by: sortNewest ? newestOrder : qualityOrder)
    }

    private func matches(_ c: BirdCall, _ f: CallFilter) -> Bool {
        switch f {
        case .all: return true
        case .qualityA: return c.quality == "A"
        case .qualityB: return c.quality == "B"
        case .song: return (c.callType ?? "").lowercased().contains("song")
        case .call: return (c.callType ?? "").lowercased().contains("call")
        }
    }

    private func qualityRank(_ q: String?) -> Int {
        switch q {
        case "A": return 0
        case "B": return 1
        case "C": return 2
        case "D": return 3
        case "E": return 4
        default: return 5
        }
    }

    /// Same order as the datapack query: featured, mirror, quality,
    /// song-first, longer first.
    private func qualityOrder(_ a: BirdCall, _ b: BirdCall) -> Bool {
        if a.isFeatured != b.isFeatured { return a.isFeatured }
        if a.isMirror != b.isMirror { return a.isMirror }
        let (ra, rb) = (qualityRank(a.quality), qualityRank(b.quality))
        if ra != rb { return ra < rb }
        let sa = (a.callType ?? "").lowercased().contains("song")
        let sb = (b.callType ?? "").lowercased().contains("song")
        if sa != sb { return sa }
        return (a.lengthSec ?? 0) > (b.lengthSec ?? 0)
    }

    private func newestOrder(_ a: BirdCall, _ b: BirdCall) -> Bool {
        let (da, db) = (a.recordedDate ?? "", b.recordedDate ?? "")
        if da != db { return da > db }
        return qualityOrder(a, b)
    }

    private var hasMore: Bool {
        if items.count >= displayCap { return false }
        if items.count < mergedFiltered().count { return true }
        return remotePage >= 1 && remotePage < remotePages && remotePage < remotePageCap
    }

    private func loadMore() {
        if shownCount < mergedFiltered().count {
            shownCount += pageSize
            rebuild()
        } else if remotePage >= 1, remotePage < remotePages,
                  remotePage < remotePageCap, !remoteLoading {
            Task { await fetchRemote(page: remotePage + 1) }
        }
    }

    private func fetchRemote(page: Int) async {
        remoteLoading = true
        defer { remoteLoading = false }
        do {
            let r = try await BirdsAPI.calls(speciesId: speciesId, page: page)
            remoteTotal = r.total
            remotePages = r.pages
            remotePage = r.page
            remoteFailed = false
            let localIds = Set(localAll.map(\.sourceRecordingId))
            let known = Set(remotePool.map(\.sourceRecordingId))
            remotePool.append(contentsOf: r.recordings
                .filter { !localIds.contains($0.xc_id) && !known.contains($0.xc_id) }
                .map { BirdCall.remote($0, speciesId: speciesId) })
            if page > 1 { shownCount += pageSize }
            rebuild()
        } catch {
            if page == 1 { remoteFailed = true }
        }
    }
}
