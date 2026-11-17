import Foundation

/// Client for the thin backend (Cloudflare Worker `birds-api`).
/// Only small dynamic payloads come from here; the catalogue is local.
enum BirdsAPI {
    static let base = URL(string: "https://birds-api.solomanjack001.workers.dev")!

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

    static func manifest() async throws -> Manifest { try await get("v1/manifest") }
    static func dailyBird() async throws -> DailyBird { try await get("v1/daily-bird") }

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
