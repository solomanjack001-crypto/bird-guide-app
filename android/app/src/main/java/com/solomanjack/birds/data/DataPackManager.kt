package com.solomanjack.birds.data

import android.content.Context
import android.database.sqlite.SQLiteDatabase
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.withContext
import okhttp3.Request
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.security.MessageDigest
import java.util.zip.GZIPInputStream

/**
 * Downloads, unpacks and opens the versioned datapack (birds.sqlite) from
 * our own server — the same flow as iOS DataPackManager: fetch the static
 * manifest, compare versions, download the .gz, inflate with the platform
 * gzip stream, verify the sqlite SHA-256, then open read-only. After the
 * first install the catalogue is fully offline.
 */
class DataPackManager(private val context: Context) {

    sealed interface Phase {
        data object Idle : Phase
        data object Checking : Phase
        data class Downloading(val fraction: Float) : Phase
        data object Ready : Phase
        data class Failed(val message: String) : Phase
    }

    private val _phase = MutableStateFlow<Phase>(Phase.Idle)
    val phase: StateFlow<Phase> = _phase

    private val prefs by lazy { context.getSharedPreferences("datapack", Context.MODE_PRIVATE) }
    private val packDir: File by lazy { File(context.filesDir, "datapack").apply { mkdirs() } }
    private val packFile: File get() = File(packDir, "birds.sqlite")

    @Volatile
    private var db: SQLiteDatabase? = null

    fun database(): SQLiteDatabase =
        db ?: throw IllegalStateException("Datapack not ready")

    suspend fun ensure() {
        if (_phase.value == Phase.Ready) return
        try {
            _phase.value = Phase.Checking
            val manifest = BirdsApi.manifest()
            val installed = prefs.getString("version", null)
            if (packFile.exists() && installed == manifest.version) {
                openDb()
                _phase.value = Phase.Ready
                return
            }
            downloadAndInstall(manifest)
            prefs.edit().putString("version", manifest.version).apply()
            openDb()
            _phase.value = Phase.Ready
        } catch (e: Exception) {
            // A previously installed pack still works offline.
            if (packFile.exists()) {
                try {
                    openDb()
                    _phase.value = Phase.Ready
                    return
                } catch (_: Exception) { /* fall through to Failed */ }
            }
            _phase.value = Phase.Failed(e.message ?: e.javaClass.simpleName)
        }
    }

    private fun openDb() {
        if (db == null) {
            db = SQLiteDatabase.openDatabase(packFile.path, null, SQLiteDatabase.OPEN_READONLY)
        }
    }

    private suspend fun downloadAndInstall(manifest: BirdsApi.Manifest) = withContext(Dispatchers.IO) {
        val gzFile = File(packDir, "birds.sqlite.gz.part")
        val tmpSqlite = File(packDir, "birds.sqlite.tmp")
        val req = Request.Builder().url(manifest.gzUrl).build()
        BirdsApi.client.newCall(req).execute().use { resp ->
            if (!resp.isSuccessful) throw IllegalStateException("HTTP ${resp.code} downloading pack")
            val body = resp.body ?: throw IllegalStateException("Empty pack body")
            val total = body.contentLength()
            body.byteStream().use { input ->
                FileOutputStream(gzFile).use { out ->
                    val buf = ByteArray(64 * 1024)
                    var read = 0L
                    while (true) {
                        val n = input.read(buf)
                        if (n < 0) break
                        out.write(buf, 0, n)
                        read += n
                        if (total > 0) _phase.value = Phase.Downloading((read.toFloat() / total) * 0.8f)
                    }
                }
            }
        }
        // Inflate with the platform gzip stream (same lesson as iOS: use the
        // system zlib, never a hand-rolled decompressor).
        GZIPInputStream(FileInputStream(gzFile)).use { gz ->
            FileOutputStream(tmpSqlite).use { out -> gz.copyTo(out, 64 * 1024) }
        }
        gzFile.delete()
        _phase.value = Phase.Downloading(0.9f)
        if (manifest.sqliteSha256 != null) {
            val actual = sha256(tmpSqlite)
            if (!actual.equals(manifest.sqliteSha256, ignoreCase = true)) {
                tmpSqlite.delete()
                throw IllegalStateException("Pack checksum mismatch")
            }
        }
        db?.close(); db = null
        if (packFile.exists()) packFile.delete()
        if (!tmpSqlite.renameTo(packFile)) throw IllegalStateException("Cannot install pack file")
        _phase.value = Phase.Downloading(1f)
    }

    private fun sha256(file: File): String {
        val digest = MessageDigest.getInstance("SHA-256")
        FileInputStream(file).use { input ->
            val buf = ByteArray(64 * 1024)
            while (true) {
                val n = input.read(buf)
                if (n < 0) break
                digest.update(buf, 0, n)
            }
        }
        return digest.digest().joinToString("") { "%02x".format(it) }
    }
}
