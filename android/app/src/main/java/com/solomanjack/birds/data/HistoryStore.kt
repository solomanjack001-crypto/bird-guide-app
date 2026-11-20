package com.solomanjack.birds.data

import android.content.Context

/** Listening history: species ids, most-recent-first, persisted in
 *  SharedPreferences. Feeds the Profile tab stats and list. */
class HistoryStore(context: Context) {
    private val prefs = context.getSharedPreferences("birds_history", Context.MODE_PRIVATE)

    fun record(speciesId: String) {
        val next = recent().toMutableList()
        next.remove(speciesId)
        next.add(0, speciesId)
        prefs.edit().putString(KEY, next.take(MAX).joinToString(",")).apply()
    }

    fun recent(): List<String> =
        (prefs.getString(KEY, "") ?: "").split(",").filter { it.isNotBlank() }

    fun listenedCount(): Int = recent().size

    private companion object {
        const val KEY = "recent_species_ids"
        const val MAX = 60
    }
}
