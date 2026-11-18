import SwiftUI

/// Tab 4 我的 (spec 02 §3.6): favorites, licenses, appearance, about.
struct MineView: View {
    let db: BirdDatabase
    @EnvironmentObject var favorites: FavoritesStore
    @EnvironmentObject var pack: DataPackManager
    @AppStorage("appearance") private var appearance = 0

    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink {
                        FavoritesPage(db: db)
                    } label: {
                        HStack {
                            Label("我的收藏", systemImage: "heart")
                            Spacer()
                            Text("\(favorites.ids.count)")
                                .foregroundStyle(Color.inkSub)
                        }
                    }
                    NavigationLink {
                        AttributionView(db: db)
                    } label: {
                        Label("数据来源与许可", systemImage: "doc.text")
                    }
                    NavigationLink {
                        FeedbackView()
                    } label: {
                        Label("反馈与纠错", systemImage: "envelope")
                    }
                }
                Section("外观") {
                    Picker("主题", selection: $appearance) {
                        Text("跟随系统").tag(0)
                        Text("浅色").tag(1)
                        Text("深色").tag(2)
                    }
                    .pickerStyle(.segmented)
                }
                Section("关于") {
                    LabeledContent("数据包版本", value: pack.packVersion ?? "-")
                    LabeledContent("物种总数", value: "11,011（AviList v2026）")
                    LabeledContent("音频数据", value: "xeno-canto")
                    LabeledContent("形态数据", value: "AVONET 2022")
                    LabeledContent("应用版本", value: "0.1.0")
                    Text("Birds 是一本随身的世界鸟类图鉴：11,011 个物种的分类、分布、形态与叫声，全部离线可用。")
                        .font(.footnote)
                        .foregroundStyle(Color.inkSub)
                }
            }
            .scrollContentBackground(.hidden)
            .paperBackground()
            .navigationTitle("我的")
        }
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
                ForEach(types, id: \.0) { Text($0.1).tag($0.0) }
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
            result = "已收到，谢谢你帮图鉴变得更准。"
            message = ""
        } catch {
            result = "发送失败，检查一下网络再试试。"
        }
    }
}
