import SwiftUI

struct SpeciesDetailView: View {
    let db: BirdDatabase
    let speciesId: String
    @EnvironmentObject var favorites: FavoritesStore
    @EnvironmentObject var audio: AudioPlayer
    @State private var detail: SpeciesDetail?

    var body: some View {
        Group {
            if let d = detail {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        header(d)
                        if let url = d.stickerURL, let u = URL(string: url) {
                            AsyncImage(url: u) { img in
                                img.resizable().scaledToFit()
                            } placeholder: {
                                ProgressView().frame(height: 180)
                            }
                            .frame(maxWidth: .infinity)
                            Text("插图 © huashu-bird-sticker（花叔），CC BY 4.0")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        taxonomy(d)
                        if let note = d.note { noteSection(note) }
                        traits(d)
                        rangeSection(d)
                        callsSection(d)
                    }
                    .padding()
                }
            } else {
                ProgressView()
            }
        }
        .navigationTitle(detail?.summary.displayName ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if detail != nil {
                Button {
                    favorites.toggle(speciesId)
                } label: {
                    Image(systemName: favorites.contains(speciesId) ? "star.fill" : "star")
                }
            }
        }
        .onAppear { detail = db.detail(for: speciesId) }
        .onDisappear { audio.stop() }
    }

    private func header(_ d: SpeciesDetail) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(d.summary.displayName).font(.largeTitle.bold())
            Text(d.summary.nameEn).font(.title3).foregroundStyle(.secondary)
            Text(d.summary.scientificName)
                .font(.body.italic())
                .foregroundStyle(.secondary)
            if let pinyin = d.pinyin {
                Text(pinyin).font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func taxonomy(_ d: SpeciesDetail) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("分类").font(.headline)
            Text("\(d.orderZh ?? d.orderEn) · \(d.familyZh ?? d.familyEn)")
            if let iucn = d.iucn {
                Text("IUCN 红色名录：\(iucn)").font(.subheadline).foregroundStyle(.secondary)
            }
            if let cp = d.chinaProtection {
                Text("中国保护级别：\(cp)").font(.subheadline).foregroundStyle(.secondary)
            }
            if let cites = d.cites {
                Text("CITES：\(cites)").font(.subheadline).foregroundStyle(.secondary)
            }
        }
    }

    private func noteSection(_ note: FieldNote) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("辨识笔记").font(.headline)
            if let impression = note.impression {
                Text(impression)
            }
            ForEach(note.marks, id: \.self) { mark in
                Label(mark, systemImage: "checkmark.circle")
                    .font(.subheadline)
            }
            if let sexAge = note.sexAge {
                Text(sexAge).font(.subheadline).foregroundStyle(.secondary)
            }
            if let fun = note.funFact {
                Text("冷知识：\(fun)").font(.subheadline)
            }
        }
    }

    private func traits(_ d: SpeciesDetail) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("体型与生态").font(.headline)
            if let mass = d.massG {
                Text("体重：\(mass >= 1000 ? String(format: "%.1f kg", mass / 1000) : String(format: "%.0f g", mass))")
                    .font(.subheadline)
            }
            if let wing = d.wingMM {
                Text("翅长：\(String(format: "%.0f mm", wing))").font(.subheadline)
            }
            if let habitat = d.habitat {
                Text("栖息地：\(habitat)").font(.subheadline)
            }
            if let migration = d.migration {
                Text("迁徙：\(migration)").font(.subheadline)
            }
            if let niche = d.trophicNiche {
                Text("食性：\(niche)").font(.subheadline)
            }
        }
    }

    private func rangeSection(_ d: SpeciesDetail) -> some View {
        Group {
            if let range = d.rangeZh ?? d.rangeText {
                VStack(alignment: .leading, spacing: 4) {
                    Text("分布").font(.headline)
                    Text(range).font(.subheadline)
                }
            }
        }
    }

    private func callsSection(_ d: SpeciesDetail) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("叫声").font(.headline)
            if d.calls.isEmpty {
                Text("暂无叫声数据").font(.subheadline).foregroundStyle(.secondary)
            }
            ForEach(d.calls) { call in
                HStack(spacing: 10) {
                    Button {
                        if let url = call.fileURL { audio.toggle(urlString: url) }
                    } label: {
                        Image(systemName: audio.playingURL == call.fileURL ? "stop.circle.fill" : "play.circle.fill")
                            .font(.title2)
                    }
                    .disabled(call.fileURL == nil)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(call.source == "xeno-canto" ? "xeno-canto" : "iNaturalist")\(call.callType.map { " · \($0)" } ?? "")\(call.isFeatured ? " · 精选" : "")")
                            .font(.subheadline)
                        Text("\(call.recordist ?? "佚名") · \(call.license)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}
