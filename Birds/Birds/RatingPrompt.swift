import Foundation

/// Review-prompt gate (docs/onboarding-and-rating.md, approved by
/// 泉 2026-11-19). The prompt itself is the system-native
/// requestReview, presented by the calling view via
/// @Environment(\.requestReview); this helper only decides whether a
/// prompt may be claimed at a given calm moment:
/// - never during the first session,
/// - at most once per 30 days,
/// - never while audio is playing.
/// The system additionally caps prompts at 3 per year on its own.
///
/// Triggers (first one to reach a calm moment wins):
/// - a perfect quiz round (5/5), claimed in QuizView's result view;
/// - having listened to 10 distinct species, counted in
///   AudioPlayer.play and claimed at the next calm moment (quiz
///   result or the 我的 tab appearing).
enum RatingPrompt {
    private static let sessionCountKey = "rating.sessionCount"
    private static let lastPromptKey = "rating.lastPromptAt"
    static let milestoneKey = "rating.speciesMilestone"

    static func noteSessionStart() {
        let n = UserDefaults.standard.integer(forKey: sessionCountKey)
        UserDefaults.standard.set(n + 1, forKey: sessionCountKey)
    }

    static var speciesMilestonePending: Bool {
        UserDefaults.standard.bool(forKey: milestoneKey)
    }

    /// Claims the right to show one prompt now. On success the
    /// milestone flag is consumed and the 30-day clock restarts.
    static func claim(isPlaying: Bool) -> Bool {
        guard !isPlaying else { return false }
        guard UserDefaults.standard.integer(forKey: sessionCountKey) >= 2 else { return false }
        let last = UserDefaults.standard.double(forKey: lastPromptKey)
        if last > 0, Date().timeIntervalSince1970 - last < 30 * 24 * 3600 { return false }
        UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: lastPromptKey)
        UserDefaults.standard.set(false, forKey: milestoneKey)
        return true
    }
}
