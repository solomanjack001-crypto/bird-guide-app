import AVFoundation
import Foundation

/// Favorite species ids, persisted locally. No account needed.
final class FavoritesStore: ObservableObject {
    @Published private(set) var ids: [String] = []
    private let key = "favorites.v1"

    init() {
        ids = UserDefaults.standard.stringArray(forKey: key) ?? []
    }

    func contains(_ id: String) -> Bool { ids.contains(id) }

    func toggle(_ id: String) {
        if let idx = ids.firstIndex(of: id) {
            ids.remove(at: idx)
        } else {
            ids.insert(id, at: 0)
        }
        UserDefaults.standard.set(ids, forKey: key)
    }
}

/// What is loaded in the player right now.
struct NowPlaying: Equatable {
    let url: String
    var title: String        // species display name
    var subtitle: String     // call type / source line
    var speciesId: String?
    var stickerURL: String?
    var sonoURL: String? = nil // sonogram for the player's dark panel
    var licenseLine: String? // 「录音 #XC123 · CC BY-NC 4.0 · 记录者 …」
}

/// App-wide single audio engine (spec 02 §2c): every surface subscribes to
/// this one state; starting a new recording replaces the current one.
final class AudioPlayer: ObservableObject {
    @Published var nowPlaying: NowPlaying?
    @Published var isPlaying = false
    @Published var currentTime: Double = 0
    @Published var duration: Double = 0
    @Published var loop = false
    /// Set when a load fails so views can show a retry affordance.
    @Published var loadFailed = false
    /// True while a newly started item is still connecting/buffering,
    /// so rows can show a spinner instead of a misleading play/pause
    /// glyph （泉 2026-11-21: tapped-but-silent reads as a missed tap).
    @Published var isLoading = false

    /// Legacy surface kept for the quiz: the URL currently loaded.
    var playingURL: String? { nowPlaying?.url }

    private var player: AVPlayer?
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private var statusObservation: NSKeyValueObservation?

    // MARK: - Playback control

    func play(_ item: NowPlaying) {
        if nowPlaying?.url == item.url {
            togglePlayPause()
            return
        }
        teardown()
        loadFailed = false
        isLoading = true
        guard let url = URL(string: item.url) else { loadFailed = true; isLoading = false; return }
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)

        let asset = AVPlayerItem(url: url)
        let p = AVPlayer(playerItem: asset)
        player = p
        nowPlaying = item
        // 「我的」stats: count each newly started recording.
        let heard = UserDefaults.standard.integer(forKey: "stats.heardCount")
        UserDefaults.standard.set(heard + 1, forKey: "stats.heardCount")
        // Rating trigger B: distinct species listened. The prompt
        // itself is claimed later at a calm moment (see RatingPrompt).
        if let sid = item.speciesId {
            var heardSpecies = Set(UserDefaults.standard.stringArray(forKey: "listenedSpecies.v1") ?? [])
            if heardSpecies.insert(sid).inserted {
                UserDefaults.standard.set(Array(heardSpecies), forKey: "listenedSpecies.v1")
                if heardSpecies.count >= 10 {
                    UserDefaults.standard.set(true, forKey: RatingPrompt.milestoneKey)
                }
            }
        }
        currentTime = 0
        duration = 0
        statusObservation = asset.observe(\.status, options: [.new]) { [weak self] it, _ in
            DispatchQueue.main.async {
                guard let self else { return }
                if it.status == .readyToPlay {
                    self.isLoading = false
                    let d = it.duration.seconds
                    if d.isFinite { self.duration = d }
                } else if it.status == .failed {
                    self.loadFailed = true
                    self.isPlaying = false
                    self.isLoading = false
                }
            }
        }
        timeObserver = p.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.25, preferredTimescale: 600), queue: .main
        ) { [weak self] t in
            guard let self else { return }
            self.currentTime = t.seconds.isFinite ? t.seconds : 0
            if let d = p.currentItem?.duration.seconds, d.isFinite, d > 0 { self.duration = d }
        }
        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime, object: asset, queue: .main
        ) { [weak self] _ in
            guard let self else { return }
            if self.loop {
                self.player?.seek(to: .zero)
                self.player?.play()
            } else {
                self.isPlaying = false
                self.currentTime = self.duration
            }
        }
        p.play()
        isPlaying = true
    }

    /// Quiz / simple call sites: play a bare URL with minimal metadata.
    func toggle(urlString: String) {
        if nowPlaying?.url == urlString {
            stop()
        } else {
            play(NowPlaying(url: urlString, title: String(localized: "叫声"), subtitle: ""))
        }
    }

    func togglePlayPause() {
        guard let p = player else { return }
        if isPlaying {
            p.pause()
            isPlaying = false
            isLoading = false
        } else {
            if duration > 0, currentTime >= duration - 0.05 { p.seek(to: .zero) }
            p.play()
            isPlaying = true
            // Resuming an item that never became ready: it is still
            // loading; the status observer clears this on ready/failed.
            if duration == 0 && !loadFailed { isLoading = true }
        }
    }

    /// Page-scoped playback （泉 2026-11-20): leaving the page that
    /// started a recording pauses it — position and state are kept,
    /// so returning to the page can resume where it left off.
    func pause() {
        guard isPlaying else { return }
        player?.pause()
        isPlaying = false
        isLoading = false
    }

    func seek(toFraction fraction: Double) {
        guard duration > 0 else { return }
        seek(toSeconds: duration * min(max(fraction, 0), 1))
    }

    func seek(toSeconds seconds: Double) {
        player?.seek(to: CMTime(seconds: seconds, preferredTimescale: 600))
        currentTime = seconds
    }

    func skip(by seconds: Double) {
        let target = currentTime + seconds
        seek(toSeconds: duration > 0 ? min(max(target, 0), duration) : max(target, 0))
    }

    func stop() {
        teardown()
        nowPlaying = nil
        isPlaying = false
        currentTime = 0
        duration = 0
    }

    private func teardown() {
        if let timeObserver, let player {
            player.removeTimeObserver(timeObserver)
        }
        timeObserver = nil
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
            self.endObserver = nil
        }
        statusObservation = nil
        player?.pause()
        player = nil
        isLoading = false
    }
}
