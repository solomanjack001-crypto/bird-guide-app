import Foundation

/// One life-list record （见过清单， 2026-11-24): a species the user
/// has seen in real life. Species-level and unique per species —
/// the entry marks the FIRST sighting (date + optional place/note);
/// repeat sightings are a birding log, which v1 deliberately is
/// not. `id` is a UUID so a future account system can merge lists.
struct LifeListEntry: Codable, Identifiable, Equatable {
    var id: UUID
    var speciesId: String
    /// Day the bird was seen, "yyyy-MM-dd" in the local calendar.
    /// Stored as a plain string so the file stays human-readable
    /// and immune to timezone drift.
    var seenDay: String
    var location: String?
    var note: String?
    var createdAt: Date
    var updatedAt: Date

    var seenDate: Date? { LifeListDay.date(from: seenDay) }
}

/// Day-string helpers for the life list ("yyyy-MM-dd").
enum LifeListDay {
    static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static func string(from date: Date) -> String { formatter.string(from: date) }
    static func date(from string: String) -> Date? { formatter.date(from: string) }
    static var today: String { string(from: Date()) }
    static var currentYearPrefix: String { String(today.prefix(4)) }
}

/// The user's life list, persisted as a JSON file in Application
/// Support — deliberately NOT in the datapack and NOT in the
/// pack-adjacent defaults: the pack is replaced wholesale on hot
/// update and must never be able to take user data with it. The
/// file lives in a system-backup-covered directory, so device
/// backups carry the list to a new phone.
final class LifeListStore: ObservableObject {
    @Published private(set) var entries: [LifeListEntry] = []
    /// Membership set for cheap lookups (guide badges); kept in
    /// sync with `entries` on every mutation. Views re-render off
    /// the @Published entries array, then read this set fresh.
    private(set) var speciesIDSet: Set<String> = []

    private struct FileEnvelope: Codable {
        var version: Int
        var entries: [LifeListEntry]
    }

    private struct ExportEnvelope: Codable {
        var version: Int
        var exportedAt: String
        var entries: [LifeListEntry]
    }

    init() {
        load()
    }

    // MARK: - Queries

    func contains(_ speciesId: String) -> Bool { speciesIDSet.contains(speciesId) }

    func entry(for speciesId: String) -> LifeListEntry? {
        entries.first { $0.speciesId == speciesId }
    }

    /// Most recent sightings first (by seen day, then by when the
    /// entry was created).
    var sortedByRecency: [LifeListEntry] {
        entries.sorted {
            if $0.seenDay != $1.seenDay { return $0.seenDay > $1.seenDay }
            return $0.createdAt > $1.createdAt
        }
    }

    func recent(_ limit: Int) -> [LifeListEntry] {
        Array(sortedByRecency.prefix(limit))
    }

    var thisYearCount: Int {
        entries.filter { $0.seenDay.hasPrefix(LifeListDay.currentYearPrefix) }.count
    }

    // MARK: - Mutations

    /// Mark a species as seen today. No-op (returning the existing
    /// entry) when it is already on the list — one entry per
    /// species, always.
    @discardableResult
    func mark(speciesId: String) -> LifeListEntry {
        if let existing = entry(for: speciesId) { return existing }
        let now = Date()
        let entry = LifeListEntry(id: UUID(), speciesId: speciesId,
                                  seenDay: LifeListDay.today,
                                  location: nil, note: nil,
                                  createdAt: now, updatedAt: now)
        entries.insert(entry, at: 0)
        speciesIDSet.insert(speciesId)
        save()
        return entry
    }

    func update(_ entry: LifeListEntry, seenDay: String, location: String?, note: String?) {
        guard let idx = entries.firstIndex(where: { $0.id == entry.id }) else { return }
        entries[idx].seenDay = seenDay
        entries[idx].location = location
        entries[idx].note = note
        entries[idx].updatedAt = Date()
        save()
    }

    func remove(speciesId: String) {
        entries.removeAll { $0.speciesId == speciesId }
        speciesIDSet.remove(speciesId)
        save()
    }

    // MARK: - Persistence

    /// Application Support/Alcedo/lifelist.json — outside the
    /// datapack tree and outside any cache the app may clear.
    private var fileURL: URL? {
        guard let base = FileManager.default.urls(
            for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        let folder = base.appendingPathComponent("Alcedo", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appendingPathComponent("lifelist.json")
    }

    private func load() {
        guard let url = fileURL,
              let data = try? Data(contentsOf: url) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        // Tolerate a missing or corrupt file: start empty rather
        // than crash; the next mutation rewrites a clean file.
        if let envelope = try? decoder.decode(FileEnvelope.self, from: data) {
            entries = envelope.entries
        } else if let bare = try? decoder.decode([LifeListEntry].self, from: data) {
            entries = bare
        } else {
            entries = []
        }
        speciesIDSet = Set(entries.map(\.speciesId))
    }

    private func save() {
        guard let url = fileURL else { return }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(
            FileEnvelope(version: 1, entries: entries)) else { return }
        try? data.write(to: url, options: .atomic)
    }

    // MARK: - Export

    /// Write the backup file ({version, exportedAt, entries}) to
    /// the temporary directory and return its URL for the share
    /// sheet. The staging file is transient by design — the store
    /// itself never lives outside Application Support.
    func exportFileURL() -> URL? {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let envelope = ExportEnvelope(
            version: 1,
            exportedAt: ISO8601DateFormatter().string(from: Date()),
            entries: sortedByRecency)
        guard let data = try? encoder.encode(envelope) else { return nil }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("alcedo-lifelist-backup.json")
        guard (try? data.write(to: url, options: .atomic)) != nil else { return nil }
        return url
    }
}
