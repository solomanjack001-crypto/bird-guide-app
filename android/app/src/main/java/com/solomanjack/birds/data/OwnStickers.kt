package com.solomanjack.birds.data

import android.content.Context
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import okhttp3.Request
import org.json.JSONObject
import java.io.File

/**
 * Manifest of the species whose sticker artwork is OUR OWN redraw
 * （泉 2026-11-23: huashu stickers dropped — that library's license
 * forbids use in competing bird apps). Only species in this set may
 * display a sticker; every other species falls back to its real
 * photos via the display chain on SpeciesSummary.
 *
 * Same bundled-seed + background-refresh shape as the datapack: the
 * seed ships in assets (own_stickers_seed.json), a persisted copy in
 * filesDir wins when present, and a background fetch of the remote
 * manifest replaces the set when its version is newer. Fetch failure
 * keeps the current set silently.
 */
class OwnStickers(context: Context) {

    private val appContext = context.applicationContext
    private val storeFile: File = File(appContext.filesDir, "own-stickers.json")

    @Volatile
    private var version: Int = 0

    @Volatile
    private var species: Set<String> = emptySet()

    init {
        loadLocal()
        refreshInBackground()
    }

    /** True when this species' sticker is our own redraw and may be shown. */
    fun has(speciesId: String): Boolean = species.contains(speciesId)

    private fun loadLocal() {
        val persisted = try {
            if (storeFile.exists()) storeFile.readText() else null
        } catch (e: Exception) {
            null
        }
        if (persisted != null && apply(persisted, persist = false)) return
        try {
            val seed = appContext.assets.open(SEED_ASSET)
                .bufferedReader().use { it.readText() }
            apply(seed, persist = false)
        } catch (e: Exception) {
            // Empty set: photos carry the UI until a fetch succeeds.
        }
    }

    private fun refreshInBackground() {
        CoroutineScope(Dispatchers.IO).launch {
            try {
                val req = Request.Builder().url(REMOTE_URL).build()
                val text = BirdsApi.client.newCall(req).execute().use { resp ->
                    if (!resp.isSuccessful) null else resp.body?.string()
                } ?: return@launch
                apply(text, persist = true)
            } catch (e: Exception) {
                // Offline or a bad payload: keep the current set.
            }
        }
    }

    /** Parses a manifest and installs it when newer than the current
     *  set. Returns true when the set changed. */
    private fun apply(text: String, persist: Boolean): Boolean {
        return try {
            val json = JSONObject(text)
            val v = json.optInt("version", 0)
            if (v <= version) return false
            val arr = json.getJSONArray("species")
            val set = HashSet<String>(arr.length())
            for (i in 0 until arr.length()) set += arr.getString(i)
            species = set
            version = v
            if (persist) {
                try {
                    storeFile.writeText(text)
                } catch (e: Exception) {
                    // The in-memory set already updated; persistence
                    // is retried on the next successful fetch.
                }
            }
            true
        } catch (e: Exception) {
            false
        }
    }

    companion object {
        private const val SEED_ASSET = "own_stickers_seed.json"
        private const val REMOTE_URL = "https://tangoai.club/birds/own-stickers.json"

        /** Full-size own-sticker URL (the only sticker path the
         *  app references since the huashu drop, 泉 2026-11-23). */
        fun fullUrl(orderEn: String, familyEn: String, speciesId: String): String =
            "https://tangoai.club/birds/own-stickers/$orderEn/$familyEn/$speciesId.webp"

        /** Thumbnail variant of an own-sticker full URL; a no-op for
         *  photo URLs, which Glide downsamples on its own. */
        fun thumbUrl(fullUrl: String): String =
            fullUrl.replace("/birds/own-stickers/", "/birds/own-stickers-thumb/")
    }
}
