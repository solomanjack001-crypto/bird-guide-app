import SwiftUI

struct DailyBirdView: View {
    let db: BirdDatabase
    @State private var daily: BirdsAPI.DailyBird?
    @State private var detail: SpeciesDetail?
    @State private var errorText: String?

    var body: some View {
        NavigationStack {
            Group {
                if let detail, let daily {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            Text(daily.date)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            if let url = detail.stickerURL, let u = URL(string: url) {
                                AsyncImage(url: u) { img in
                                    img.resizable().scaledToFit()
                                } placeholder: {
                                    ProgressView().frame(height: 200)
                                }
                                .frame(maxWidth: .infinity)
                            }
                            Text(detail.summary.displayName).font(.largeTitle.bold())
                            Text("\(detail.summary.nameEn) · \(detail.summary.scientificName)")
                                .foregroundStyle(.secondary)
                            if let note = daily.note {
                                Text(note)
                            } else if let impression = detail.note?.impression {
                                Text(impression)
                            }
                            NavigationLink {
                                SpeciesDetailView(db: db, speciesId: detail.summary.id)
                            } label: {
                                Text("查看完整图鉴页")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                        }
                        .padding()
                    }
                } else if let errorText {
                    VStack(spacing: 12) {
                        Text("每日一鸟没加载出来").font(.headline)
                        Text(errorText).font(.footnote).foregroundStyle(.secondary)
                        Button("重试") { Task { await load() } }
                    }
                    .padding()
                } else {
                    ProgressView("正在选今天的鸟…")
                }
            }
            .navigationTitle("每日一鸟")
        }
        .task { await load() }
    }

    private func load() async {
        do {
            let d = try await BirdsAPI.dailyBird()
            daily = d
            detail = db.detail(for: d.species_id)
            if detail == nil { errorText = "本地图鉴里没找到这只鸟" }
        } catch {
            errorText = error.localizedDescription
        }
    }
}
