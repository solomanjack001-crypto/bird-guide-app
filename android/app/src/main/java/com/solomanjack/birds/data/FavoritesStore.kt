package com.solomanjack.birds.data

import android.content.Context

/** Favorite species ids, persisted in SharedPreferences (same role as
 *  the iOS favorites store; the Profile tab reads this in M2). */
class FavoritesStore(context: Context) {
    private val prefs = context.getSharedPreferences("favorites", Context.MODE_PRIVATE)

    fun ids(): Set<String> = prefs.getStringSet(KEY, emptySet()) ?: emptySet()

    fun contains(id: String): Boolean = ids().contains(id)

    fun toggle(id: String): Boolean {
        val next = ids().toMutableSet()
        val nowFavorite = if (next.contains(id)) {
            next.remove(id)
            false
        } else {
            next.add(id)
            true
        }
        prefs.edit().putStringSet(KEY, next).apply()
        return nowFavorite
    }

    private companion object {
        const val KEY = "favorite_species_ids"
    }
}
