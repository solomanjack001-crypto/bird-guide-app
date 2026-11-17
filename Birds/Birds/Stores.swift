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

/// One shared player for call recordings and quiz audio.
final class AudioPlayer: ObservableObject {
    @Published var playingURL: String?
    private var player: AVPlayer?
    private var endObserver: NSObjectProtocol?

    func toggle(urlString: String) {
        if playingURL == urlString {
            stop()
            return
        }
        stop()
        guard let url = URL(string: urlString) else { return }
        let item = AVPlayerItem(url: url)
        player = AVPlayer(playerItem: item)
        playingURL = urlString
        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main
        ) { [weak self] _ in self?.stop() }
        player?.play()
    }

    func stop() {
        player?.pause()
        player = nil
        playingURL = nil
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
            self.endObserver = nil
        }
    }
}
