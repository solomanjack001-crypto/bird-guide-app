import zlib
import Foundation

/// Downloads, unpacks and opens the versioned datapack (birds.sqlite).
/// The pack lives in Application Support; its version is tracked against
/// the backend manifest so a new Release reaches the app without an update.
@MainActor
final class DataPackManager: ObservableObject {
    enum Phase: Equatable {
        case checking
        case downloading
        case unpacking
        case ready
        case failed(String)
    }

    @Published var phase: Phase = .checking
    private(set) var database: BirdDatabase?
    private(set) var packVersion: String?

    private var packURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("birds.sqlite")
    }

    private let versionKey = "datapack.version"

    func bootstrap() async {
        phase = .checking
        let installed = UserDefaults.standard.string(forKey: versionKey)
        if installed != nil, FileManager.default.fileExists(atPath: packURL.path),
           let db = BirdDatabase(path: packURL.path) {
            database = db
            packVersion = installed
            phase = .ready
            // Refresh in the background; a newer pack applies next launch.
            Task { await self.refreshIfNewer(installed: installed!) }
            return
        }
        await downloadAndInstall()
    }

    private func refreshIfNewer(installed: String) async {
        guard let manifest = try? await BirdsAPI.manifest(),
              manifest.version != installed else { return }
        // downloadAndInstall swaps the file and reopens the database;
        // views rebuild from the new handle (kept simple for v0.1).
        if await downloadAndInstall(manifest: manifest) {
            UserDefaults.standard.set(manifest.version, forKey: versionKey)
        }
    }

    @discardableResult
    private func downloadAndInstall(manifest: BirdsAPI.Manifest? = nil) async -> Bool {
        do {
            let m: BirdsAPI.Manifest
            if let manifest {
                m = manifest
            } else {
                m = try await BirdsAPI.manifest()
            }
            guard let gzString = m.downloads["sqlite_gz"], let gzURL = URL(string: gzString) else {
                throw URLError(.badURL)
            }
            // A background refresh (database already open) must not bounce
            // the UI back to the loading screen, so only drive the phase
            // while there is no usable database yet.
            if database == nil { phase = .downloading }
            let (tmp, resp) = try await URLSession.shared.download(from: gzURL)
            guard (resp as? HTTPURLResponse)?.statusCode == 200 else {
                throw URLError(.badServerResponse)
            }
            if database == nil { phase = .unpacking }
            let staging = packURL.appendingPathExtension("new")
            try? FileManager.default.removeItem(at: staging)
            try Self.gunzip(source: tmp, destination: staging)
            let unpackedSize = (try? FileManager.default.attributesOfItem(atPath: staging.path))?[.size] as? Int ?? -1
            try? FileManager.default.removeItem(at: packURL)
            try FileManager.default.moveItem(at: staging, to: packURL)
            // Validate BEFORE stamping the version: a corrupt unpack must
            // not be recorded as installed, or every later launch would
            // keep reusing the bad file.
            guard let db = BirdDatabase(path: packURL.path) else {
                try? FileManager.default.removeItem(at: packURL)
                throw PackError.invalidPack(unpackedSize: unpackedSize)
            }
            UserDefaults.standard.set(m.version, forKey: versionKey)
            database = db
            packVersion = m.version
            phase = .ready
            return true
        } catch {
            if database == nil { phase = .failed(error.localizedDescription) }
            return false
        }
    }

    // MARK: - gzip

    /// Inflates a .gz file (RFC 1952) with the system zlib `inflate`
    /// (windowBits = MAX_WBITS + 16, i.e. the gzip wrapper), then writes
    /// the result out in one go. The pack is ~72 MB unpacked, fine to
    /// hold in memory briefly.
    ///
    /// This replaces a hand-rolled rebuild for the Compression
    /// framework (fake zlib header + raw DEFLATE + a manually
    /// accumulated Adler-32 trailer fed last): the download was fine
    /// but decoding failed on device every time (gunzipFailed with the
    /// exact published gz size, verified 2026-11-18). zlib inflate is
    /// the canonical decoder and checks the gzip CRC itself.
    static func gunzip(source: URL, destination: URL) throws {
        let data = try Data(contentsOf: source)
        guard data.count > 18, data[0] == 0x1f, data[1] == 0x8b, data[2] == 8 else {
            let magic = data.prefix(4).map { String(format: "%02x", $0) }.joined(separator: " ")
            throw PackError.badGzip(size: data.count, magic: magic)
        }

        var stream = z_stream()
        guard inflateInit2_(&stream, MAX_WBITS + 16, ZLIB_VERSION, Int32(MemoryLayout<z_stream>.size)) == Z_OK else {
            throw PackError.gunzipFailed(gzSize: data.count)
        }
        defer { inflateEnd(&stream) }

        let chunkSize = 1 << 20
        var chunk = [UInt8](repeating: 0, count: chunkSize)
        var output = Data()
        output.reserveCapacity(80 << 20)
        var streamEnded = false

        data.withUnsafeBytes { raw in
            stream.next_in = UnsafeMutablePointer(mutating: raw.bindMemory(to: UInt8.self).baseAddress!)
            stream.avail_in = uInt(data.count)
            while !streamEnded {
                var status: Int32 = Z_OK
                chunk.withUnsafeMutableBufferPointer { dst in
                    stream.next_out = dst.baseAddress!
                    stream.avail_out = uInt(chunkSize)
                    status = inflate(&stream, Z_NO_FLUSH)
                }
                let produced = chunkSize - Int(stream.avail_out)
                if produced > 0 {
                    output.append(contentsOf: chunk[0..<produced])
                }
                if status == Z_STREAM_END {
                    streamEnded = true
                } else if status != Z_OK {
                    break
                } else if produced == 0 && stream.avail_in == 0 {
                    break // truncated stream: no progress possible
                }
            }
        }
        guard streamEnded else {
            throw PackError.gunzipFailed(gzSize: data.count)
        }
        try output.write(to: destination)
    }
    }
}

/// Stage-tagged datapack errors so a failure screenshot names the exact
/// step and byte counts instead of a bare NSURLError code.
enum PackError: LocalizedError {
    /// The downloaded file is not a gzip stream at all.
    case badGzip(size: Int, magic: String)
    /// The gzip stream failed to decode.
    case gunzipFailed(gzSize: Int)
    /// Decoding finished but the result is not a valid pack database.
    case invalidPack(unpackedSize: Int)

    var errorDescription: String? {
        switch self {
        case .badGzip(let size, let magic):
            return "下载到的文件不是 gzip（\(size) 字节，开头 \(magic)）"
        case .gunzipFailed(let gzSize):
            return "数据包解压失败（gz \(gzSize) 字节）"
        case .invalidPack(let unpackedSize):
            return "解压结果不是有效数据库（\(unpackedSize) 字节）"
        }
    }
}
