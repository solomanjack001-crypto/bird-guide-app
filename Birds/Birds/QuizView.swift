import StoreKit
import SwiftUI

/// 猜叫声 quiz tab （晨雾青谷， 方案 A): progress segments, streak
/// pill, glass question card with a big gradient play button, and a
/// 2×2 sticker option grid with correct / dim states.
struct QuizView: View {
    let db: BirdDatabase
    @EnvironmentObject var audio: AudioPlayer
    @EnvironmentObject var ownStickers: OwnStickerStore
    @Environment(\.requestReview) private var requestReview
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Horizontal shake offset for a wrong pick.
    @State private var shakeOffset: CGFloat = 0
    @State private var quiz: BirdsAPI.Quiz?
    @State private var index = 0
    @State private var picked: String?
    @State private var score = 0
    @State private var streak = 0
    @State private var errorText: String?
    @AppStorage("stats.quizAttempts") private var quizAttempts = 0
    @AppStorage("stats.quizCorrect") private var quizCorrect = 0

    var body: some View {
        NavigationStack {
            content
        }
        // Page-scoped playback （泉 2026-11-20).
        .onDisappear { audio.pause() }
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
                        .foregroundStyle(Color.mossDeep)
                }
                .padding()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ProgressView("正在出题…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .paperBackground()
        .toolbar(.hidden, for: .navigationBar)
        .task { await load() }
        .onDisappear {
            // Only stop audio that belongs to this quiz, not other playback.
            if let url = audio.playingURL,
               quiz?.questions.contains(where: { $0.audio_url == url }) == true {
                audio.stop()
            }
        }
    }

    // MARK: - Header

    private func header(total: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("每日 \(total) 题 · 第 \(min(index + 1, total)) 题")
                .font(.system(size: 12, weight: .semibold))
                .tracking(1)
                .foregroundStyle(Color.moss)
                .padding(.top, 14)
            Text("猜叫声")
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(Color.ink)
                .padding(.top, 3)
            // Progress segments (mock `.q-progress`)
            HStack(spacing: 6) {
                ForEach(0..<total, id: \.self) { i in
                    Capsule()
                        .fill(segmentColor(i))
                        .frame(height: 5)
                }
            }
            .padding(.top, 16)
            if streak >= 2 {
                HStack {
                    Spacer()
                    Text(streakText(total: total))
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundStyle(Color.dyn(0xB26A24, 0xF7B955))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 5)
                        .background(Color.ochre.opacity(0.14), in: Capsule())
                    Spacer()
                }
                .padding(.top, 12)
            }
        }
    }

    private func segmentColor(_ i: Int) -> Color {
        if i < index { return Color.moss.opacity(0.45) }
        if i == index { return picked != nil ? Color.moss.opacity(0.45) : Color.moss }
        return Color.moss.opacity(0.16)
    }

    private func streakText(total: Int) -> String {
        let remaining = total - index - (picked != nil ? 0 : 1)
        if remaining > 0, streak + remaining == total {
            return String(localized: "连对 \(streak) 题 · 再对 \(remaining) 题满贯")
        }
        return String(localized: "连对 \(streak) 题")
    }

    // MARK: - Question

    private func questionView(_ q: BirdsAPI.Quiz.Question, total: Int) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header(total: total)
                questionCard(q)
                    .padding(.top, 16)
                optionsGrid(q)
                    .padding(.top, 16)
                if picked != nil {
                    Button(LocalizedStringKey(index + 1 < total ? "下一题" : "看成绩")) {
                        picked = nil
                        shakeOffset = 0
                        index += 1
                    }
                    .font(.system(size: 15.5, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 54)
                    .padding(.vertical, 15)
                    .background(LinearGradient.cta, in: Capsule())
                    .shadow(color: Color.moss.opacity(0.4), radius: 12, y: 5)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 20)
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
    }

    private func questionCard(_ q: BirdsAPI.Quiz.Question) -> some View {
        VStack(spacing: 0) {
            Text("听声音，猜猜是谁？")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(Color.ink)
            Text("录音：\(q.recordist ?? String(localized: "佚名")) · \(q.license)")
                .font(.system(size: 11.5))
                .foregroundStyle(Color.inkSub)
                .padding(.top, 3)
            Button {
                audio.toggle(urlString: q.audio_url)
            } label: {
                Image(systemName: audio.playingURL == q.audio_url ? "stop.fill" : "play.fill")
                    .font(.system(size: 26))
                    .foregroundStyle(.white)
                    .frame(width: 74, height: 74)
                    .background(LinearGradient.cta, in: Circle())
                    .shadow(color: Color.moss.opacity(0.4), radius: 11, y: 5)
            }
            .buttonStyle(.plain)
            .padding(.top, 16)
            EQBars(barCount: 5, height: 20, playing: audio.playingURL == q.audio_url)
                .padding(.top, 14)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
        .padding(.horizontal, 20)
        .glassCard(radius: 26)
    }

    private func optionsGrid(_ q: BirdsAPI.Quiz.Question) -> some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            ForEach(q.options, id: \.species_id) { opt in
                optionCard(q, opt)
            }
        }
    }

    private func optionCard(_ q: BirdsAPI.Quiz.Question, _ opt: BirdsAPI.Quiz.Option) -> some View {
        let summary = db.summary(for: opt.species_id)
        let isAnswer = opt.species_id == q.answer_species_id
        let isPicked = picked == opt.species_id
        let answered = picked != nil
        return Button {
            guard picked == nil else { return }
            picked = opt.species_id
            quizAttempts += 1
            if isAnswer {
                score += 1
                streak += 1
                quizCorrect += 1
            } else {
                streak = 0
                shakeWrongPick()
            }
            audio.stop()
        } label: {
            VStack(spacing: 0) {
                CutoutView(urlString: summary?.displayImageURL(own: ownStickers), height: 56)
                    .padding(.top, 14)
                Text(summary?.displayName
                     ?? (AppLanguage.isChinese ? (opt.name_zh ?? opt.name_en) : opt.name_en))
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundStyle(Color.ink)
                    .lineLimit(1)
                    .padding(.top, 5)
                    .padding(.bottom, 12)
            }
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(answered && isAnswer ? Color.dyn(0xEAF9F1, 0x14301F) : Color.glassFill)
            )
            .overlay {
                if answered && isAnswer {
                    // Correct: 青碧 → 晨光琥珀 gradient border
                    // (brandFlow) instead of the old flat green.
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(LinearGradient.brandFlow, lineWidth: 2)
                } else {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(
                            answered && isPicked ? Color.danger : Color.glassBorder,
                            lineWidth: answered && isPicked ? 2 : 1.5)
                }
            }
            .overlay(alignment: .topTrailing) {
                if answered && isAnswer {
                    Image(systemName: "checkmark")
                        .font(.system(size: 12, weight: .heavy))
                        .foregroundStyle(.white)
                        .frame(width: 24, height: 24)
                        .background(Color(hex: 0x35B96F), in: Circle())
                        .offset(x: 6, y: -8)
                }
            }
            .opacity(answered && !isAnswer ? 0.45 : 1)
            // Correct card pops slightly with a soft teal glow;
            // wrong pick shakes (offset only). Both are
            // transform/opacity effects — layout never moves.
            .scaleEffect(answered && isAnswer && !reduceMotion ? 1.03 : 1)
            .offset(x: answered && isPicked && !isAnswer ? shakeOffset : 0)
            .shadow(color: answered && isAnswer ? Color.moss.opacity(0.35) : Color.clear,
                    radius: answered && isAnswer ? 12 : 0, y: 4)
            .animation(reduceMotion ? nil
                       : .spring(response: 0.38, dampingFraction: 0.6),
                       value: picked)
        }
        .buttonStyle(.plain)
    }

    /// Light horizontal shake for a wrong pick: −6 → 6 → −3 → 0.
    /// Reduce Motion keeps the existing red-border feedback only.
    private func shakeWrongPick() {
        guard !reduceMotion else { return }
        withAnimation(.easeInOut(duration: 0.07)) { shakeOffset = -6 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.07) {
            withAnimation(.easeInOut(duration: 0.07)) { shakeOffset = 6 }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
            withAnimation(.easeInOut(duration: 0.07)) { shakeOffset = -3 }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.21) {
            withAnimation(.easeInOut(duration: 0.07)) { shakeOffset = 0 }
        }
    }

    // MARK: - Result

    private func resultView(total: Int) -> some View {
        VStack(spacing: 0) {
            header(total: total)
            VStack(spacing: 0) {
                Text("成绩")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Color.ink)
                Text("\(score) / \(total)")
                    .font(.system(size: 44, weight: .bold))
                    .foregroundStyle(Color.ink)
                    .padding(.top, 8)
                Text(score == total ? "全对，耳朵太灵了！" : "多听多练，下次更好。")
                    .font(.subheadline)
                    .foregroundStyle(Color.inkSub)
                    .padding(.top, 4)
                Button("再来一组") { Task { await load() } }
                    .font(.system(size: 15.5, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 44)
                    .padding(.vertical, 14)
                    .background(LinearGradient.cta, in: Capsule())
                    .shadow(color: Color.moss.opacity(0.4), radius: 12, y: 5)
                    .padding(.top, 20)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 28)
            .padding(.horizontal, 20)
            .glassCard(radius: 26)
            .padding(.top, 16)
            Spacer()
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 24)
        .onAppear {
            // Rating triggers (docs/onboarding-and-rating.md): a
            // perfect round claims a prompt here; the 10-distinct-
            // species milestone, if reached earlier, is also claimed
            // at this calm moment. RatingPrompt applies the session,
            // 30-day and not-playing gates.
            if score == total || RatingPrompt.speciesMilestonePending {
                if RatingPrompt.claim(isPlaying: audio.isPlaying) {
                    requestReview()
                }
            }
        }
    }

    private func load() async {
        quiz = nil
        errorText = nil
        index = 0
        picked = nil
        score = 0
        streak = 0
        do {
            quiz = try await BirdsAPI.quiz(count: 5)
        } catch {
            errorText = error.localizedDescription
        }
    }
}
