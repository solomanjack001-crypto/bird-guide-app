import Compression
import Foundation

/// Downloads, unpacks and opens the versioned datapack (birds.sqlite).
/// The pack lives in Application Support; its version is tracked against
/// the backend manifest so a new Release reaches the app without an update.
@MainActor
final class DataPackManager: ObservableObject {
    enum Phase {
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
            let m = try await manifest ?? BirdsAPI.manifest()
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
            try? FileManager.default.removeItem(at: packURL)
            try FileManager.default.moveItem(at: staging, to: packURL)
            UserDefaults.standard.set(m.version, forKey: versionKey)
            guard let db = BirdDatabase(path: packURL.path) else {
                throw URLError(.cannotDecodeContentData)
            }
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

    /// Inflates a .gz file (RFC 1952) with the Compression framework's
    /// raw-DEFLATE stream decoder, writing to disk in chunks.
    static func gunzip(source: URL, destination: URL) throws {
        let data = try Data(contentsOf: source)
        guard data.count > 18, data[0] == 0x1f, data[1] == 0x8b, data[2] == 8 else {
            throw URLError(.cannotDecodeContentData)
        }
        var offset = 10
        let flags = data[3]
        if flags & 0x04 != 0 { // FEXTRA
            let xlen = Int(data[offset]) | (Int(data[offset + 1]) << 8)
            offset += 2 + xlen
        }
        if flags & 0x08 != 0 { // FNAME, zero-terminated
            while data[offset] != 0 { offset += 1 }
            offset += 1
        }
        if flags & 0x10 != 0 { // FCOMMENT, zero-terminated
            while data[offset] != 0 { offset += 1 }
            offset += 1
        }
        if flags & 0x02 != 0 { offset += 2 } // FHCRC
        let deflate = [UInt8](data.subdata(in: offset..<(data.count - 8)))

        FileManager.default.createFile(atPath: destination.path, contents: nil)
        let out = try FileHandle(forWritingTo: destination)
        defer { try? out.close() }

        var stream = compression_stream()
        guard compression_stream_init(&stream, COMPRESSION_STREAM_DECODE, COMPRESSION_ZLIB) == COMPRESSION_STATUS_OK else {
            throw URLError(.cannotDecodeContentData)
        }
        defer { compression_stream_destroy(&stream) }

        let chunkSize = 1 << 20
        var outBuffer = [UInt8](repeating: 0, count: chunkSize)
        var srcIndex = 0
        var status = COMPRESSION_STATUS_OK
        while status != COMPRESSION_STATUS_END {
            if stream.src_size == 0 {
                let end = min(srcIndex + chunkSize, deflate.count)
                stream.src_size = end - srcIndex
                srcIndex = end
            }
            let finished = srcIndex >= deflate.count && stream.src_size == 0
            status = deflate.withUnsafeBufferPointer { srcBuf in
                outBuffer.withUnsafeMutableBufferPointer { dstBuf in
                    stream.src_ptr = srcBuf.baseAddress!.advanced(by: srcIndex - stream.src_size)
                    stream.dst_ptr = dstBuf.baseAddress!
                    stream.dst_size = chunkSize
                    return compression_stream_process(&stream, finished ? Int32(COMPRESSION_STREAM_FINALIZE.rawValue) : 0)
                }
            }
            guard status == COMPRESSION_STATUS_OK || status == COMPRESSION_STATUS_END else {
                throw URLError(.cannotDecodeContentData)
            }
            let produced = chunkSize - stream.dst_size
            if produced > 0 {
                try out.write(contentsOf: Data(outBuffer[0..<produced]))
            }
            if finished && status == COMPRESSION_STATUS_OK && produced == 0 {
                throw URLError(.cannotDecodeContentData)
            }
        }
    }
}
