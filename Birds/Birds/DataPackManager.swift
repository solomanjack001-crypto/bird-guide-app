import Compression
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

    /// Inflates a .gz file (RFC 1952) with the Compression framework's
    /// zlib stream decoder, writing to disk in chunks.
    ///
    /// NOTE: `COMPRESSION_ZLIB` decodes a zlib (RFC 1950) stream, not raw
    /// DEFLATE — feeding it the bare payload fails with "incorrect header
    /// check", so a first launch would download fine and then die in
    /// unpacking every time. The stream fed to the decoder is therefore
    /// rebuilt as zlib: the 2-byte header `78 9C`, then the raw DEFLATE
    /// payload, then the 4-byte Adler-32 of the decompressed bytes. The
    /// Adler-32 can only be known once the output exists, so it is
    /// accumulated while writing and fed last, with FINALIZE; the decoder
    /// verifies it and reports END only on a match.
    static func gunzip(source: URL, destination: URL) throws {
        let data = try Data(contentsOf: source)
        guard data.count > 18, data[0] == 0x1f, data[1] == 0x8b, data[2] == 8 else {
            let magic = data.prefix(4).map { String(format: "%02x", $0) }.joined(separator: " ")
            throw PackError.badGzip(size: data.count, magic: magic)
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
        // zlib header + raw DEFLATE payload; the Adler-32 trailer is
        // appended after decoding, once the output is known.
        let input = [UInt8]([0x78, 0x9C]) + [UInt8](data.subdata(in: offset..<(data.count - 8)))

        FileManager.default.createFile(atPath: destination.path, contents: nil)
        let out = try FileHandle(forWritingTo: destination)
        defer { try? out.close() }

        let chunkSize = 1 << 20
        var outBuffer = [UInt8](repeating: 0, count: chunkSize)
        // The memberwise initializer wants non-nil pointers. These values
        // are never dereferenced: compression_stream_init resets the
        // stream, and every process call below sets fresh pointers.
        var stream = outBuffer.withUnsafeMutableBufferPointer { dst in
            input.withUnsafeBufferPointer { src in
                compression_stream(dst_ptr: dst.baseAddress!, dst_size: 0,
                                   src_ptr: src.baseAddress!, src_size: 0, state: nil)
            }
        }
        guard compression_stream_init(&stream, COMPRESSION_STREAM_DECODE, COMPRESSION_ZLIB) == COMPRESSION_STATUS_OK else {
            throw PackError.gunzipFailed(gzSize: data.count)
        }
        defer { compression_stream_destroy(&stream) }
        var adlerA: UInt32 = 1
        var adlerB: UInt32 = 0

        func writeProduced(_ count: Int) throws {
            guard count > 0 else { return }
            try out.write(contentsOf: Data(outBuffer[0..<count]))
            for byte in outBuffer[0..<count] {
                adlerA = (adlerA + UInt32(byte)) % 65521
                adlerB = (adlerB + adlerA) % 65521
            }
        }

        var srcIndex = 0
        var status = COMPRESSION_STATUS_OK
        while status == COMPRESSION_STATUS_OK {
            if stream.src_size == 0 {
                if srcIndex >= input.count { break } // all input fed; Adler goes next
                let end = min(srcIndex + chunkSize, input.count)
                stream.src_size = end - srcIndex
                srcIndex = end
            }
            status = input.withUnsafeBufferPointer { srcBuf in
                outBuffer.withUnsafeMutableBufferPointer { dstBuf in
                    stream.src_ptr = srcBuf.baseAddress!.advanced(by: srcIndex - stream.src_size)
                    stream.dst_ptr = dstBuf.baseAddress!
                    stream.dst_size = chunkSize
                    return compression_stream_process(&stream, 0)
                }
            }
            guard status == COMPRESSION_STATUS_OK || status == COMPRESSION_STATUS_END else {
                throw PackError.gunzipFailed(gzSize: data.count)
            }
            try writeProduced(chunkSize - stream.dst_size)
        }
        if status == COMPRESSION_STATUS_END {
            return // lenient decoder finished without the trailer; output is written
        }
        guard status == COMPRESSION_STATUS_OK else {
            throw PackError.gunzipFailed(gzSize: data.count)
        }

        // Feed the Adler-32 trailer (big-endian) and finalize; the decoder
        // verifies it and reports END only on a match. Looped because one
        // call may fill the output buffer before reaching END.
        let adler = (adlerB << 16) | adlerA
        var trailer = [
            UInt8((adler >> 24) & 0xFF), UInt8((adler >> 16) & 0xFF),
            UInt8((adler >> 8) & 0xFF), UInt8(adler & 0xFF),
        ]
        var trailerStatus = COMPRESSION_STATUS_OK
        var trailerRounds = 0
        while trailerStatus == COMPRESSION_STATUS_OK, trailerRounds < 16 {
            trailerRounds += 1
            let firstRound = trailerRounds == 1
            trailerStatus = trailer.withUnsafeBufferPointer { buf in
                outBuffer.withUnsafeMutableBufferPointer { dstBuf in
                    stream.src_ptr = buf.baseAddress!
                    stream.src_size = firstRound ? buf.count : 0
                    stream.dst_ptr = dstBuf.baseAddress!
                    stream.dst_size = chunkSize
                    return compression_stream_process(&stream, Int32(COMPRESSION_STREAM_FINALIZE.rawValue))
                }
            }
            guard trailerStatus == COMPRESSION_STATUS_OK || trailerStatus == COMPRESSION_STATUS_END else {
                throw PackError.gunzipFailed(gzSize: data.count)
            }
            try writeProduced(chunkSize - stream.dst_size)
        }
        guard trailerStatus == COMPRESSION_STATUS_END else {
            throw PackError.gunzipFailed(gzSize: data.count)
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
