import SwiftUI

struct ProfileView: View {
    let db: BirdDatabase
    @EnvironmentObject var favorites: FavoritesStore
    @EnvironmentObject var pack: DataPackManager

    var body: some View {
        NavigationStack {
            List {
                Section("我的收藏") {
                    if favorites.ids.isEmpty {
                        Text("还没有收藏。在物种页点右上角的星星就会出现在这里。")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    ForEach(favorites.ids, id: \.self) { id in
                        if let sp = db.summary(for: id) {
                            NavigationLink {
                                SpeciesDetailView(db: db, speciesId: id)
                            } label: {
                                SpeciesRow(species: sp)
                            }
                        }
                    }
                }
                Section {
                    NavigationLink {
                        AttributionView(db: db)
                    } label: {
                        Label("数据来源与授权", systemImage: "doc.text")
                    }
                    NavigationLink {
                        FeedbackView()
                    } label: {
                        Label("反馈与纠错", systemImage: "envelope")
                    }
                }
                Section {
                    LabeledContent("数据包版本", value: pack.packVersion ?? "-")
                    LabeledContent("物种总数", value: "11,011（AviList v2026）")
                }
            }
            .navigationTitle("我的")
        }
    }
}

struct AttributionView: View {
    let db: BirdDatabase

    var body: some View {
        List(db.sources()) { src in
            VStack(alignment: .leading, spacing: 4) {
                Text(src.name).font(.headline)
                Text(src.license).font(.caption).foregroundStyle(.secondary)
                Text(src.attribution).font(.subheadline)
                if let url = src.url, let u = URL(string: url) {
                    Link(url, destination: u).font(.caption)
                }
            }
            .padding(.vertical, 2)
        }
        .navigationTitle("数据来源与授权")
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
