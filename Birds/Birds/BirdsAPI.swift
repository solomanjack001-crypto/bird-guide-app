import Foundation

/// Client for the thin backend, self-hosted on our own server
/// (tangoai.club, migrated from the Cloudflare Worker on 2026-11-19 —
/// 泉： the App talks to our own backend directly). Only small dynamic
/// payloads come from here; the catalogue is local.
enum BirdsAPI {
    static let base = URL(string: "https://tangoai.club")!

    struct Manifest: Decodable {
        struct GzInfo: Decodable {
            let file: String
            let size_bytes: Int
            let sha256: String
        }
        let version: String
        let built: String
        let sqlite_gz: GzInfo
        let downloads: [String: String]
    }

    struct DailyBird: Decodable {
        let date: String
        let species_id: String
        let note: String?
        let source: String
    }

    struct Quiz: Decodable {
        struct Option: Decodable, Hashable {
            let species_id: String
            let name_zh: String?
            let name_en: String
        }
        struct Question: Decodable {
            let audio_url: String
            let call_type: String?
            let license: String
            let recordist: String?
            let source_page: String
            let options: [Option]
            let answer_species_id: String
        }
        let count: Int
        let questions: [Question]
    }

    private static func get<T: Decodable>(_ path: String) async throws -> T {
        let (data, resp) = try await URLSession.shared.data(from: base.appendingPathComponent(path))
        guard (resp as? HTTPURLResponse)?.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(T.self, from: data)
    }

    /// Full recording list for one species. The datapack carries only
    /// the top picks; the complete lists are static files on our own
    /// server (tangoai.club/birds/calls/<species_id>.json), generated
    /// from our own crawl — no third-party API at runtime.
    struct RemoteCalls: Decodable {
        struct Recording: Decodable {
            let xc_id: String
            let quality: String?
            let type: String?
            let length_sec: Double?
            let country: String?
            let date: String?
            let recordist: String?
            let license: String
            let license_url: String?
            let file_url: String?
            /// Our own mirror of this recording (top picks per species);
            /// playback prefers it over the xeno-canto source.
            let mirror_url: String?
            let sono_url: String?
            let page_url: String?
        }
        let species_id: String
        let total: Int
        let page: Int
        let pages: Int
        let recordings: [Recording]
    }

    /// The datapack manifest is a static file on our own server
    /// (tangoai.club/birds/pack/, 泉 2026-11-19: species data and
    /// images self-hosted). The dynamic endpoints below (daily bird,
    /// quiz, feedback) are served by the self-hosted birds-api
    /// service on the same server.
    static func manifest() async throws -> Manifest {
        let url = URL(string: "https://tangoai.club/birds/pack/manifest.json")!
        let (data, resp) = try await URLSession.shared.data(from: url)
        guard (resp as? HTTPURLResponse)?.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(Manifest.self, from: data)
    }
    static func dailyBird() async throws -> DailyBird { try await get("v1/daily-bird") }

    // Full-list responses are cached per species; the species
    // detail page warms the cache as soon as it opens (泉
    // 2026-11-20: switching species should request its data
    // proactively), so the recordings page renders instantly
    // instead of fetching only after navigation.
    /// Lock-guarded cache; the lock lives in synchronous methods so
    /// async callers stay clear of the Swift 6 NSLock diagnostics.
    private final class CallsCache {
        private var store: [String: RemoteCalls] = [:]
        private let lock = NSLock()
        func get(_ speciesId: String) -> RemoteCalls? {
            lock.lock(); defer { lock.unlock() }
            return store[speciesId]
        }
        func set(_ speciesId: String, _ value: RemoteCalls) {
            lock.lock(); defer { lock.unlock() }
            store[speciesId] = value
        }
    }
    private static let callsCache = CallsCache()

    static func prefetchCalls(speciesId: String) {
        guard callsCache.get(speciesId) == nil else { return }
        Task { _ = try? await calls(speciesId: speciesId, page: 1) }
    }

    static func calls(speciesId: String, page: Int = 1) async throws -> RemoteCalls {
        // One static file per species carries the complete list, so
        // `page` is ignored (the payload always has page 1 of 1).
        if let hit = callsCache.get(speciesId) { return hit }
        let url = URL(string: "https://tangoai.club/birds/calls/\(speciesId).json")!
        let (data, resp) = try await URLSession.shared.data(from: url)
        guard (resp as? HTTPURLResponse)?.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }
        let decoded = try JSONDecoder().decode(RemoteCalls.self, from: data)
        callsCache.set(speciesId, decoded)
        return decoded
    }

    static func quiz(count: Int = 5) async throws -> Quiz {
        var comps = URLComponents(url: base.appendingPathComponent("v1/quiz"),
                                  resolvingAgainstBaseURL: false)!
        comps.queryItems = [URLQueryItem(name: "count", value: String(count))]
        let (data, resp) = try await URLSession.shared.data(from: comps.url!)
        guard (resp as? HTTPURLResponse)?.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(Quiz.self, from: data)
    }

    static func sendFeedback(type: String, speciesId: String?, message: String) async throws {
        var req = URLRequest(url: base.appendingPathComponent("v1/feedback"))
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "content-type")
        var payload: [String: Any] = [
            "type": type,
            "message": message,
            "app_version": "0.1.0",
            "platform": "iOS",
        ]
        if let speciesId, !speciesId.isEmpty { payload["species_id"] = speciesId }
        req.httpBody = try JSONSerialization.data(withJSONObject: payload)
        let (_, resp) = try await URLSession.shared.data(for: req)
        guard let code = (resp as? HTTPURLResponse)?.statusCode, (200..<300).contains(code) else {
            throw URLError(.badServerResponse)
        }
    }
}
