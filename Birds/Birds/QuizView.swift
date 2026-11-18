import SwiftUI

/// 猜叫声 quiz — its own tab (prototype v2 tab bar).
struct QuizView: View {
    @EnvironmentObject var audio: AudioPlayer
    @State private var quiz: BirdsAPI.Quiz?
    @State private var index = 0
    @State private var picked: String?
    @State private var score = 0
    @State private var errorText: String?

    var body: some View {
        NavigationStack {
            content
        }
    }

    private var content: some View {
        Group {
            if let quiz {
                if index < quiz.questions.count {
                    questionView(quiz.questions[index], total: quiz.count)
                } else {
                    resultView(total: quiz.count)
                }
            } else if let errorText {
                VStack(spacing: 12) {
                    Text("题目没加载出来").font(.headline).foregroundStyle(Color.ink)
                    Text(errorText).font(.footnote).foregroundStyle(Color.inkSub)
                    Button("重试") { Task { await load() } }
                        .foregroundStyle(Color.moss)
                }
                .padding()
            } else {
                ProgressView("正在出题…")
            }
        }
        .paperBackground()
        .navigationTitle("猜叫声")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .onDisappear {
            // Only stop audio that belongs to this quiz, not other playback.
            if let url = audio.playingURL,
               quiz?.questions.contains(where: { $0.audio_url == url }) == true {
                audio.stop()
            }
        }
    }

    private func questionView(_ q: BirdsAPI.Quiz.Question, total: Int) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("第 \(index + 1) / \(total) 题 · 已答对 \(score)")
                    .font(.subheadline)
                    .foregroundStyle(Color.inkSub)
                Button {
                    audio.toggle(urlString: q.audio_url)
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: audio.playingURL == q.audio_url ? "stop.fill" : "play.fill")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 44, height: 44)
                            .background(Color.moss, in: Circle())
                        Text(audio.playingURL == q.audio_url ? "停止播放" : "播放这段叫声")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(Color.moss)
                        Spacer()
                    }
                }
                .buttonStyle(.plain)
                Text("录音：\(q.recordist ?? "佚名") · \(q.license)")
                    .font(.caption)
                    .foregroundStyle(Color.inkSub)
                ForEach(q.options, id: \.species_id) { opt in
                    Button {
                        guard picked == nil else { return }
                        picked = opt.species_id
                        if opt.species_id == q.answer_species_id { score += 1 }
                        audio.stop()
                    } label: {
                        HStack {
                            Text(opt.name_zh ?? opt.name_en)
                                .foregroundStyle(Color.ink)
                            Spacer()
                            if picked != nil {
                                if opt.species_id == q.answer_species_id {
                                    Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.moss)
                                } else if opt.species_id == picked {
                                    Image(systemName: "xmark.circle.fill").foregroundStyle(Color.danger)
                                }
                            }
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.searchFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
                if picked != nil {
                    Button(index + 1 < total ? "下一题" : "看成绩") {
                        picked = nil
                        index += 1
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color.moss)
                }
            }
            .padding(16)
        }
    }

    private func resultView(total: Int) -> some View {
        VStack(spacing: 16) {
            Text("成绩").font(.title2.bold()).foregroundStyle(Color.ink)
            Text("\(score) / \(total)")
                .font(.system(size: 44, weight: .bold))
                .foregroundStyle(Color.ink)
            Text(score == total ? "全对，耳朵太灵了！" : "多听多练，下次更好。")
                .foregroundStyle(Color.inkSub)
            Button("再来一组") { Task { await load() } }
                .buttonStyle(.borderedProminent)
                .tint(Color.moss)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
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
