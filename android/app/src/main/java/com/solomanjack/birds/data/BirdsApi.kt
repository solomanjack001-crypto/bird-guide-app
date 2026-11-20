package com.solomanjack.birds.data

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.RequestBody.Companion.toRequestBody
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

    /** One quiz round from the self-hosted birds-api. */
    suspend fun quiz(count: Int = 5): Quiz {
        val root = getJson("$BASE/v1/quiz?count=$count")
        val questions = ArrayList<QuizQuestion>()
        val arr = root.getJSONArray("questions")
        for (i in 0 until arr.length()) {
            val q = arr.getJSONObject(i)
            val opts = ArrayList<QuizOption>()
            val oarr = q.getJSONArray("options")
            for (j in 0 until oarr.length()) {
                val o = oarr.getJSONObject(j)
                opts += QuizOption(
                    speciesId = o.getString("species_id"),
                    nameZh = o.clean("name_zh"),
                    nameEn = o.optString("name_en"),
                )
            }
            questions += QuizQuestion(
                audioUrl = q.getString("audio_url"),
                callType = q.clean("call_type"),
                license = q.clean("license"),
                recordist = q.clean("recordist"),
                options = opts,
                answerSpeciesId = q.getString("answer_species_id"),
            )
        }
        return Quiz(root.optInt("count", questions.size), questions)
    }

    /** POST /v1/feedback; true when the server accepted it. */
    suspend fun feedback(type: String, message: String): Boolean =
        withContext(Dispatchers.IO) {
            try {
                val body = JSONObject()
                    .put("type", type)
                    .put("message", message)
                    .toString()
                    .toRequestBody("application/json".toMediaType())
                val req = Request.Builder().url("$BASE/v1/feedback").post(body).build()
                client.newCall(req).execute().use { it.isSuccessful }
            } catch (e: Exception) {
                false
            }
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
                recordist = r.clean("recordist"),
                license = r.clean("license"),
                quality = r.clean("quality"),
                callType = r.clean("type"),
                lengthSec = if (r.has("length_sec") && !r.isNull("length_sec")) r.getDouble("length_sec") else null,
                country = r.clean("country"),
                fileUrl = r.clean("file_url"),
                mirrorUrl = r.clean("mirror_url"),
                sonoUrl = r.clean("sono_url"),
                pageUrl = r.clean("page_url"),
            )
        }
        return out
    }

    /// org.json turns JSON null into the literal string "null";
    /// treat blank and "null" as absent.
    private fun org.json.JSONObject.clean(key: String): String? =
        optString(key).takeIf { it.isNotBlank() && !it.equals("null", ignoreCase = true) }
}
