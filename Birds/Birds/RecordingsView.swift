import SwiftUI

/// All recordings of one species (spec 02 §3.4): single-select filter
/// chips, quality/newest sort, 30-per-page loading capped at 200.
struct RecordingsView: View {
    let db: BirdDatabase
    let speciesId: String
    let speciesName: String
    let stickerURL: String?

    @State private var filter: CallFilter = .all
    @State private var sortNewest = false
    @State private var items: [BirdCall] = []
    @State private var total = 0

    private let pageSize = 30
    private let displayCap = 200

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
                        Button("质量优先") { sortNewest = false; reload() }
                        Button("最新优先") { sortNewest = true; reload() }
                    } label: {
                        Label(sortNewest ? "最新优先" : "质量优先", systemImage: "arrow.up.arrow.down")
                            .font(.subheadline)
                            .foregroundStyle(Color.moss)
                    }
                }
                LazyVStack(spacing: 8) {
                    ForEach(items) { call in
                        CallRow(call: call, speciesName: speciesName, stickerURL: stickerURL)
                    }
                }
                if items.count < min(total, displayCap) {
                    Button {
                        loadMore()
                    } label: {
                        Text("加载更多")
                            .font(.subheadline)
                            .foregroundStyle(Color.moss)
                            .frame(maxWidth: .infinity, minHeight: 44, maxHeight: 44)
                    }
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
        .onAppear { reload() }
    }

    private var chips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(CallFilter.allCases, id: \.self) { f in
                    Button {
                        filter = f
                        reload()
                    } label: {
                        Text(f.rawValue)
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

    private func reload() {
        total = db.callCount(for: speciesId, filter: filter)
        items = db.calls(for: speciesId, filter: filter,
                         sort: sortNewest ? .newestFirst : .qualityFirst,
                         limit: pageSize, offset: 0)
    }

    private func loadMore() {
        let more = db.calls(for: speciesId, filter: filter,
                            sort: sortNewest ? .newestFirst : .qualityFirst,
                            limit: pageSize, offset: items.count)
        items.append(contentsOf: more)
    }
}
