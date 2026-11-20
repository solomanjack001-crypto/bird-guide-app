package com.solomanjack.birds.data

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import okhttp3.OkHttpClient
import okhttp3.Request
import org.json.JSONObject
import java.util.concurrent.TimeUnit

/**
 * Client for our own backend on tangoai.club (same endpoints as iOS):
 * the datapack manifest is a static file; daily-bird / quiz are served by
 * the self-hosted birds-api; full call lists are static per-species JSON.
 * No third-party API is called at runtime.
 */
object BirdsApi {
    const val BASE = "https://tangoai.club"
    private const val MANIFEST_URL = "$BASE/birds/pack/manifest.json"

    val client: OkHttpClient by lazy {
        OkHttpClient.Builder()
            .connectTimeout(20, TimeUnit.SECONDS)
            .readTimeout(60, TimeUnit.SECONDS)
            .build()
    }

    data class Manifest(
        val version: String,
        val gzUrl: String,
        val sqliteSha256: String?,
    )

    private suspend fun getJson(url: String): JSONObject = withContext(Dispatchers.IO) {
        val req = Request.Builder().url(url).build()
        client.newCall(req).execute().use { resp ->
            if (!resp.isSuccessful) throw IllegalStateException("HTTP ${resp.code} for $url")
            JSONObject(resp.body?.string() ?: throw IllegalStateException("Empty body for $url"))
        }
    }

    suspend fun manifest(): Manifest {
        val root = getJson(MANIFEST_URL)
        val downloads = root.optJSONObject("downloads")
        val gzInfo = root.optJSONObject("sqlite_gz")
        val gzUrl = downloads?.optString("sqlite_gz")?.takeIf { it.isNotBlank() }
            ?: "$BASE/birds/pack/${gzInfo?.optString("file") ?: "birds.sqlite.gz"}"
        val sqliteSha = root.optJSONObject("sqlite")?.optString("sha256")?.takeIf { it.isNotBlank() }
        return Manifest(root.getString("version"), gzUrl, sqliteSha)
    }

    /** Returns the species id of today's bird, or null on any failure. */
    suspend fun dailyBirdSpeciesId(): String? = try {
        getJson("$BASE/v1/daily-bird").optString("species_id").takeIf { it.isNotBlank() }
    } catch (e: Exception) {
        null
    }

    /** Full recording list for one species (static file on our server). */
    suspend fun remoteCalls(speciesId: String): List<BirdCall> {
        val root = getJson("$BASE/birds/calls/$speciesId.json")
        val arr = root.optJSONArray("recordings") ?: return emptyList()
        val out = ArrayList<BirdCall>(arr.length())
        for (i in 0 until arr.length()) {
            val r = arr.getJSONObject(i)
            val xcId = r.optString("xc_id")
            out += BirdCall(
                id = "remote-$xcId",
                speciesId = speciesId,
                source = "xeno-canto",
                recordist = r.optString("recordist").takeIf { it.isNotBlank() },
                license = r.optString("license").takeIf { it.isNotBlank() },
                quality = r.optString("quality").takeIf { it.isNotBlank() },
                callType = r.optString("type").takeIf { it.isNotBlank() },
                lengthSec = if (r.has("length_sec") && !r.isNull("length_sec")) r.getDouble("length_sec") else null,
                country = r.optString("country").takeIf { it.isNotBlank() },
                fileUrl = r.optString("file_url").takeIf { it.isNotBlank() },
                mirrorUrl = r.optString("mirror_url").takeIf { it.isNotBlank() },
                sonoUrl = r.optString("sono_url").takeIf { it.isNotBlank() },
                pageUrl = r.optString("page_url").takeIf { it.isNotBlank() },
            )
        }
        return out
    }
}
