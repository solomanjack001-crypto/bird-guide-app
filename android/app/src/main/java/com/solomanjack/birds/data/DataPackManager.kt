package com.solomanjack.birds.data

import android.content.Context
import android.database.sqlite.SQLiteDatabase
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import okhttp3.Request
import org.json.JSONObject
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
 *
 * First launch installs the BUNDLED seed pack (assets/birds.sqlite.gz +
 * bundled-pack.json, staged by scripts/fetch-bundled-pack.sh) so new
 * users never wait on a download （泉 2026-11-20: 全量集成 + 后台热更新）.
 * The download path remains as the fallback, and a background manifest
 * refresh stages newer packs as "pending" — they swap in on next launch.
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
            applyPendingSwap()
            val installed = prefs.getString("version", null)
            if (packFile.exists() && installed != null) {
                openDb()
                _phase.value = Phase.Ready
                refreshInBackground(installed)
                return
            }
            // First launch: bundled seed before any network.
            if (installBundledSeed()) {
                openDb()
                _phase.value = Phase.Ready
                refreshInBackground(prefs.getString("version", null))
                return
            }
            val manifest = BirdsApi.manifest()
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

    private val pendingFile: File get() = File(packDir, "birds.sqlite.pending")

    /** A background refresh stages newer packs as pending; the swap
     *  happens here, before the database is opened. */
    private fun applyPendingSwap() {
        val pendingVersion = prefs.getString("pending_version", null) ?: return
        if (!pendingFile.exists()) {
            prefs.edit().remove("pending_version").apply()
            return
        }
        if (packFile.exists()) packFile.delete()
        if (pendingFile.renameTo(packFile)) {
            prefs.edit()
                .putString("version", pendingVersion)
                .remove("pending_version")
                .apply()
        }
    }

    /** Background manifest check: a newer pack downloads to the pending
     *  file and applies next launch (the live db handle is untouched). */
    private fun refreshInBackground(installed: String?) {
        CoroutineScope(Dispatchers.IO).launch {
            try {
                val manifest = BirdsApi.manifest()
                if (manifest.version != installed &&
                    manifest.version != prefs.getString("pending_version", null)
                ) {
                    downloadAndInstall(manifest, target = pendingFile, drivePhase = false)
                    prefs.edit().putString("pending_version", manifest.version).apply()
                }
            } catch (_: Exception) { /* offline is fine */ }
        }
    }

    /** Installs the seed pack shipped in assets. Verified against the
     *  inflated sqlite SHA-256 in bundled-pack.json. Any problem returns
     *  false and the caller falls back to downloading. */
    private fun installBundledSeed(): Boolean {
        return try {
            val meta = context.assets.open("bundled-pack.json")
                .bufferedReader().use { it.readText() }
            val json = JSONObject(meta)
            val version = json.getString("version")
            val expectedSha = json.optString("sqlite_sha256")
            val tmpSqlite = File(packDir, "birds.sqlite.tmp")
            context.assets.open("birds.sqlite.gz").use { raw ->
                GZIPInputStream(raw).use { gz ->
                    FileOutputStream(tmpSqlite).use { out -> gz.copyTo(out, 64 * 1024) }
                }
            }
            if (expectedSha.isNotEmpty() &&
                !sha256(tmpSqlite).equals(expectedSha, ignoreCase = true)
            ) {
                tmpSqlite.delete()
                return false
            }
            if (packFile.exists()) packFile.delete()
            if (!tmpSqlite.renameTo(packFile)) return false
            prefs.edit().putString("version", version).apply()
            true
        } catch (e: Exception) {
            false
        }
    }

    private fun openDb() {
        if (db == null) {
            db = SQLiteDatabase.openDatabase(packFile.path, null, SQLiteDatabase.OPEN_READONLY)
        }
    }

    private suspend fun downloadAndInstall(
        manifest: BirdsApi.Manifest,
        target: File = packFile,
        drivePhase: Boolean = true,
    ) = withContext(Dispatchers.IO) {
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
                        if (total > 0 && drivePhase) {
                            _phase.value = Phase.Downloading((read.toFloat() / total) * 0.8f)
                        }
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
        if (drivePhase) _phase.value = Phase.Downloading(0.9f)
        if (manifest.sqliteSha256 != null) {
            val actual = sha256(tmpSqlite)
            if (!actual.equals(manifest.sqliteSha256, ignoreCase = true)) {
                tmpSqlite.delete()
                throw IllegalStateException("Pack checksum mismatch")
            }
        }
        if (target == packFile) {
            db?.close(); db = null
        }
        if (target.exists()) target.delete()
        if (!tmpSqlite.renameTo(target)) throw IllegalStateException("Cannot install pack file")
        if (drivePhase) _phase.value = Phase.Downloading(1f)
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
