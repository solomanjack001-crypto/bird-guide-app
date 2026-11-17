import SwiftUI

struct QuizView: View {
    @EnvironmentObject var audio: AudioPlayer
    @State private var quiz: BirdsAPI.Quiz?
    @State private var index = 0
    @State private var picked: String?
    @State private var score = 0
    @State private var errorText: String?

    var body: some View {
        NavigationStack {
            Group {
                if let quiz {
                    if index < quiz.questions.count {
                        questionView(quiz.questions[index], total: quiz.count)
                    } else {
                        resultView(total: quiz.count)
                    }
                } else if let errorText {
                    VStack(spacing: 12) {
                        Text("题目没加载出来").font(.headline)
                        Text(errorText).font(.footnote).foregroundStyle(.secondary)
                        Button("重试") { Task { await load() } }
                    }
                    .padding()
                } else {
                    ProgressView("正在出题…")
                }
            }
            .navigationTitle("猜叫声")
        }
        .task { await load() }
        .onDisappear { audio.stop() }
    }

    private func questionView(_ q: BirdsAPI.Quiz.Question, total: Int) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("第 \(index + 1) / \(total) 题 · 已答对 \(score)")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Button {
                audio.toggle(urlString: q.audio_url)
            } label: {
                Label(audio.playingURL == q.audio_url ? "停止播放" : "播放这段叫声",
                      systemImage: audio.playingURL == q.audio_url ? "stop.circle.fill" : "play.circle.fill")
                    .font(.title3)
            }
            Text("录音：\(q.recordist ?? "佚名") · \(q.license)")
                .font(.caption)
                .foregroundStyle(.secondary)
            ForEach(q.options, id: \.species_id) { opt in
                Button {
                    guard picked == nil else { return }
                    picked = opt.species_id
                    if opt.species_id == q.answer_species_id { score += 1 }
                    audio.stop()
                } label: {
                    HStack {
                        Text(opt.name_zh ?? opt.name_en)
                        Spacer()
                        if picked != nil {
                            if opt.species_id == q.answer_species_id {
                                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                            } else if opt.species_id == picked {
                                Image(systemName: "xmark.circle.fill").foregroundStyle(.red)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.bordered)
            }
            if picked != nil {
                Button(index + 1 < total ? "下一题" : "看成绩") {
                    picked = nil
                    index += 1
                }
                .buttonStyle(.borderedProminent)
            }
            Spacer()
        }
        .padding()
    }

    private func resultView(total: Int) -> some View {
        VStack(spacing: 16) {
            Text("成绩").font(.title2.bold())
            Text("\(score) / \(total)").font(.system(size: 44, weight: .bold))
            Text(score == total ? "全对，耳朵太灵了！" : "多听多练，下次更好。")
                .foregroundStyle(.secondary)
            Button("再来一组") { Task { await load() } }
                .buttonStyle(.borderedProminent)
        }
        .padding()
    }

    private func load() async {
        quiz = nil
        errorText = nil
        index = 0
        picked = nil
        score = 0
        do {
            quiz = try await BirdsAPI.quiz(count: 5)
        } catch {
            errorText = error.localizedDescription
        }
    }
}
