package com.solomanjack.birds.data

import android.content.Context
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.time.Instant
import java.time.LocalDate
import java.util.UUID

/**
 * One life-list record （见过清单， 2026-11-24): a species the user
 * has seen in real life. Species-level and unique per species — the
 * entry marks the FIRST sighting (date + optional place/note);
 * repeat sightings are a birding log, which v1 deliberately is not.
 * `id` is a UUID so a future account system can merge lists.
 * Mirrors iOS LifeListStore.swift, including the JSON field names,
 * so backups stay interchangeable between platforms.
 */
data class LifeListEntry(
    val id: String,
    val speciesId: String,
    /** Day the bird was seen, "yyyy-MM-dd" in the local calendar.
     *  Stored as a plain string so the file stays human-readable
     *  and immune to timezone drift. */
    val seenDay: String,
    val location: String?,
    val note: String?,
    /** ISO-8601 instants (Instant.toString()). */
    val createdAt: String,
    val updatedAt: String,
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("id", id)
        put("speciesId", speciesId)
        put("seenDay", seenDay)
        put("location", location ?: JSONObject.NULL)
        put("note", note ?: JSONObject.NULL)
        put("createdAt", createdAt)
        put("updatedAt", updatedAt)
    }

    companion object {
        fun fromJson(o: JSONObject): LifeListEntry? {
            val speciesId = o.optString("speciesId").takeIf { it.isNotBlank() }
                ?: return null
            val seenDay = o.optString("seenDay").takeIf { it.isNotBlank() }
                ?: return null
            return LifeListEntry(
                id = o.optString("id").takeIf { it.isNotBlank() }
                    ?: UUID.randomUUID().toString(),
                speciesId = speciesId,
                seenDay = seenDay,
                location = o.optString("location")
                    .takeIf { it.isNotBlank() && !it.equals("null", ignoreCase = true) },
                note = o.optString("note")
                    .takeIf { it.isNotBlank() && !it.equals("null", ignoreCase = true) },
                createdAt = o.optString("createdAt"),
                updatedAt = o.optString("updatedAt"),
            )
        }
    }
}

/** Day-string helpers for the life list ("yyyy-MM-dd"). */
object LifeListDay {
    fun string(date: LocalDate): String = date.toString()

    fun date(day: String): LocalDate? = try {
        LocalDate.parse(day)
    } catch (e: Exception) {
        null
    }

    val today: String get() = LocalDate.now().toString()
    val currentYearPrefix: String get() = LocalDate.now().year.toString()
}

/**
 * The user's life list, persisted as a JSON file in internal
 * storage (filesDir/lifelist.json) — deliberately NOT in the
 * datapack DB and NOT beside it: the pack is replaced wholesale on
 * hot update and must never be able to take user data with it.
 * filesDir is covered by Android Auto Backup, so device backups
 * carry the list to a new phone. Mirrors iOS LifeListStore.
 */
class LifeListStore(context: Context) {

    private val file = File(context.filesDir, "lifelist.json")

    private val _entries = MutableStateFlow<List<LifeListEntry>>(emptyList())
    /** All entries, newest marks first; Compose surfaces collect
     *  this and derive membership sets from it. */
    val entries: StateFlow<List<LifeListEntry>> = _entries.asStateFlow()

    init {
        _entries.value = load()
    }

    // MARK: - Queries

    fun contains(speciesId: String): Boolean =
        _entries.value.any { it.speciesId == speciesId }

    /** Membership set for cheap lookups (guide badges). */
    val speciesIdSet: Set<String>
        get() = _entries.value.mapTo(HashSet()) { it.speciesId }

    fun entryFor(speciesId: String): LifeListEntry? =
        _entries.value.firstOrNull { it.speciesId == speciesId }

    /** Most recent sightings first (by seen day, then by when the
     *  entry was created). */
    val sortedByRecency: List<LifeListEntry>
        get() = _entries.value.sortedWith(
            compareByDescending<LifeListEntry> { it.seenDay }
                .thenByDescending { instantOrMin(it.createdAt) }
        )

    fun recent(limit: Int): List<LifeListEntry> = sortedByRecency.take(limit)

    val thisYearCount: Int
        get() = _entries.value.count {
            it.seenDay.startsWith(LifeListDay.currentYearPrefix)
        }

    // MARK: - Mutations

    /**
     * Mark a species as seen today. No-op (returning the existing
     * entry) when it is already on the list — one entry per
     * species, always.
     */
    fun mark(speciesId: String): LifeListEntry {
        entryFor(speciesId)?.let { return it }
        val now = Instant.now().toString()
        val entry = LifeListEntry(
            id = UUID.randomUUID().toString(),
            speciesId = speciesId,
            seenDay = LifeListDay.today,
            location = null,
            note = null,
            createdAt = now,
            updatedAt = now,
        )
        _entries.value = listOf(entry) + _entries.value
        save()
        return entry
    }

    fun update(entry: LifeListEntry, seenDay: String, location: String?, note: String?) {
        val idx = _entries.value.indexOfFirst { it.id == entry.id }
        if (idx < 0) return
        val next = _entries.value.toMutableList()
        next[idx] = next[idx].copy(
            seenDay = seenDay,
            location = location,
            note = note,
            updatedAt = Instant.now().toString(),
        )
        _entries.value = next
        save()
    }

    fun remove(speciesId: String) {
        _entries.value = _entries.value.filterNot { it.speciesId == speciesId }
        save()
    }

    // MARK: - Persistence

    private fun load(): List<LifeListEntry> {
        // Tolerate a missing or corrupt file: start empty rather
        // than crash; the next mutation rewrites a clean file.
        val text = try {
            if (file.exists()) file.readText() else return emptyList()
        } catch (e: Exception) {
            return emptyList()
        }
        return try {
            val trimmed = text.trim()
            val arr: JSONArray? = when {
                trimmed.startsWith("{") ->
                    JSONObject(trimmed).optJSONArray("entries")
                trimmed.startsWith("[") -> JSONArray(trimmed)
                else -> null
            }
            if (arr == null) return emptyList()
            val out = ArrayList<LifeListEntry>(arr.length())
            for (i in 0 until arr.length()) {
                arr.optJSONObject(i)?.let { o ->
                    LifeListEntry.fromJson(o)?.let { out += it }
                }
            }
            out
        } catch (e: Exception) {
            emptyList()
        }
    }

    private fun save() {
        try {
            val arr = JSONArray()
            _entries.value.forEach { arr.put(it.toJson()) }
            val envelope = JSONObject().apply {
                put("version", 1)
                put("entries", arr)
            }
            file.writeText(envelope.toString(2))
        } catch (e: Exception) {
            // Persistence is best-effort per mutation; the in-memory
            // list stays authoritative for this session.
        }
    }

    // MARK: - Export

    /** The backup payload ({version, exportedAt, entries}) as a
     *  pretty JSON string; the UI writes it to a cache file and
     *  shares that file via FileProvider. */
    fun exportJson(): String {
        val arr = JSONArray()
        sortedByRecency.forEach { arr.put(it.toJson()) }
        return JSONObject().apply {
            put("version", 1)
            put("exportedAt", Instant.now().toString())
            put("entries", arr)
        }.toString(2)
    }

    private fun instantOrMin(iso: String): Instant = try {
        Instant.parse(iso)
    } catch (e: Exception) {
        Instant.MIN
    }
}
