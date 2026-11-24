package com.solomanjack.birds.ui

import android.content.Context
import android.content.Intent
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.ArrowBack
import androidx.compose.material.icons.filled.Search
import androidx.compose.material.icons.filled.Share
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.DatePicker
import androidx.compose.material3.DatePickerDialog
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.SelectableDates
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.rememberDatePickerState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.content.FileProvider
import com.solomanjack.birds.BirdsApp
import com.solomanjack.birds.R
import com.solomanjack.birds.data.AppLanguage
import com.solomanjack.birds.data.FamilyInfo
import com.solomanjack.birds.data.LifeListDay
import com.solomanjack.birds.data.LifeListEntry
import com.solomanjack.birds.data.LifeListStore
import com.solomanjack.birds.data.OrderInfo
import com.solomanjack.birds.data.SpeciesSummary
import com.solomanjack.birds.theme.BirdsColors
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.io.File
import java.time.Instant
import java.time.LocalDate
import java.time.YearMonth
import java.time.ZoneOffset
import java.time.format.DateTimeFormatter
import java.util.Locale

/**
 * Life List screen （见过清单， P1 — mirrors iOS LifeListView):
 * stats header, 按时间/按分类 toggle, search, grouped rows with
 * sticker-first thumbnails, tap → species detail, long-press →
 * edit dialog. The list is the user's own data — locked species
 * appear with the standard single-image chain, like the guide.
 */
@Composable
fun LifeListScreen(
    app: BirdsApp,
    onBack: () -> Unit,
    onOpenSpecies: (String) -> Unit,
    onGoGuide: () -> Unit,
) {
    val repo = remember { app.repository() }
    val dark = isSystemInDarkTheme()
    val context = LocalContext.current
    val entries by app.lifeList.entries.collectAsState()

    var summaries by remember { mutableStateOf<Map<String, SpeciesSummary>>(emptyMap()) }
    var orders by remember { mutableStateOf<List<OrderInfo>>(emptyList()) }
    var familiesByOrder by remember { mutableStateOf<Map<String, List<FamilyInfo>>>(emptyMap()) }
    var query by rememberSaveable { mutableStateOf("") }
    var byTaxonomy by rememberSaveable { mutableStateOf(false) }
    var editing by remember { mutableStateOf<LifeListEntry?>(null) }

    LaunchedEffect(entries) {
        val loaded = withContext(Dispatchers.IO) {
            val map = entries.mapNotNull { e ->
                repo.speciesById(e.speciesId)?.let { e.speciesId to it }
            }.toMap()
            val ords = repo.orders()
            val fams = map.values.map { it.orderEn }.distinct()
                .associateWith { repo.families(it) }
            Triple(map, ords, fams)
        }
        summaries = loaded.first
        orders = loaded.second
        familiesByOrder = loaded.third
    }

    // Hoisted labels (stringResource is @Composable; nothing below
    // the LazyColumn scope level may call it).
    val titleLabel = stringResource(R.string.lifelist_title)
    val totalLabel = stringResource(R.string.lifelist_total, entries.size)
    val newThisYearLabel = stringResource(R.string.lifelist_new_this_year)
    val orderTag = stringResource(R.string.tag_order)
    val familyTag = stringResource(R.string.tag_family)
    val byTimeLabel = stringResource(R.string.lifelist_by_time)
    val byTaxonomyLabel = stringResource(R.string.lifelist_by_taxonomy)
    val searchHint = stringResource(R.string.lifelist_search_hint)
    val emptyTitle = stringResource(R.string.lifelist_empty_title)
    val emptyBody = stringResource(R.string.lifelist_empty_body)
    val goGuideLabel = stringResource(R.string.lifelist_go_guide)

    val orderCount = summaries.values.map { it.orderEn }.distinct().size
    val familyCount = summaries.values.map { it.familyEn }.distinct().size
    val statsLine =
        "$newThisYearLabel ${app.lifeList.thisYearCount} · $orderTag $orderCount · $familyTag $familyCount"

    val q = query.trim().lowercase()
    val visible = entries.filter { e ->
        if (q.isEmpty()) return@filter true
        val sp = summaries[e.speciesId] ?: return@filter false
        sp.displayName.lowercase().contains(q) ||
            sp.scientificName.lowercase().contains(q) ||
            (sp.nameZh?.contains(query.trim()) == true) ||
            (sp.nameEn?.lowercase()?.contains(q) == true)
    }
    val recency = compareByDescending<LifeListEntry> { it.seenDay }
        .thenByDescending { instantOrMin(it.createdAt) }
    val visibleSorted = visible.sortedWith(recency)

    Column(Modifier.fillMaxSize()) {
        // Top bar: back + title + export.
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(start = 24.dp, end = 24.dp, top = 8.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            GlassCircleButton(onClick = onBack) {
                Icon(
                    Icons.Filled.ArrowBack, contentDescription = null,
                    tint = BirdsColors.ink(dark), modifier = Modifier.size(20.dp),
                )
            }
            Spacer(Modifier.width(12.dp))
            Text(
                titleLabel,
                fontSize = 20.sp, fontWeight = FontWeight.Bold,
                color = BirdsColors.ink(dark),
            )
            Spacer(Modifier.weight(1f))
            GlassCircleButton(onClick = { shareLifeListBackup(context, app.lifeList) }) {
                Icon(
                    Icons.Filled.Share,
                    contentDescription = stringResource(R.string.lifelist_export),
                    tint = BirdsColors.ink(dark), modifier = Modifier.size(19.dp),
                )
            }
        }

        // Stats header.
        Column(
            Modifier
                .fillMaxWidth()
                .padding(start = 24.dp, end = 24.dp, top = 14.dp),
        ) {
            Text(
                totalLabel,
                fontSize = 22.sp, fontWeight = FontWeight.ExtraBold,
                color = BirdsColors.ink(dark),
            )
            Text(
                statsLine,
                fontSize = 12.sp, color = BirdsColors.inkSub(dark),
                modifier = Modifier.padding(top = 3.dp),
            )
        }

        // 按时间 / 按分类 toggle.
        Row(
            modifier = Modifier.padding(start = 24.dp, end = 24.dp, top = 14.dp),
            horizontalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            PillChip(byTimeLabel, selected = !byTaxonomy) { byTaxonomy = false }
            PillChip(byTaxonomyLabel, selected = byTaxonomy) { byTaxonomy = true }
        }

        // Search field (same glass treatment as the guide's).
        GlassCard(
            modifier = Modifier
                .fillMaxWidth()
                .padding(start = 24.dp, end = 24.dp, top = 12.dp),
            radius = 22,
        ) {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(44.dp)
                    .padding(horizontal = 16.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Icon(
                    Icons.Filled.Search, contentDescription = null,
                    tint = BirdsColors.inkSub(dark), modifier = Modifier.size(18.dp),
                )
                Spacer(Modifier.width(8.dp))
                BasicTextField(
                    value = query,
                    onValueChange = { query = it },
                    singleLine = true,
                    textStyle = TextStyle(fontSize = 14.sp, color = BirdsColors.ink(dark)),
                    cursorBrush = SolidColor(BirdsColors.moss(dark)),
                    modifier = Modifier.weight(1f),
                    decorationBox = { inner ->
                        Box(
                            modifier = Modifier.fillMaxWidth(),
                            contentAlignment = Alignment.CenterStart,
                        ) {
                            if (query.isEmpty()) {
                                Text(
                                    searchHint,
                                    fontSize = 14.sp, color = BirdsColors.inkSub(dark),
                                )
                            }
                            inner()
                        }
                    },
                )
            }
        }

        if (entries.isEmpty()) {
            // Empty state: silhouette + copy + guide CTA.
            Column(
                modifier = Modifier
                    .fillMaxSize()
                    .padding(horizontal = 40.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.Center,
            ) {
                StickerView(null, size = 96)
                Text(
                    emptyTitle,
                    fontSize = 17.sp, fontWeight = FontWeight.Bold,
                    color = BirdsColors.ink(dark),
                    modifier = Modifier.padding(top = 16.dp),
                )
                Text(
                    emptyBody,
                    fontSize = 13.sp, lineHeight = 19.sp,
                    color = BirdsColors.inkSub(dark),
                    textAlign = TextAlign.Center,
                    modifier = Modifier.padding(top = 8.dp),
                )
                Button(
                    onClick = onGoGuide,
                    colors = ButtonDefaults.buttonColors(
                        containerColor = BirdsColors.mossDeep(dark)),
                    modifier = Modifier.padding(top = 18.dp),
                ) { Text(goGuideLabel) }
            }
        } else {
            LazyColumn(
                modifier = Modifier.fillMaxSize(),
                contentPadding = androidx.compose.foundation.layout.PaddingValues(
                    start = 24.dp, end = 24.dp, top = 14.dp, bottom = 24.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                if (q.isNotEmpty()) {
                    items(visibleSorted, key = { "flat-${it.id}" }) { entry ->
                        LifeListRow(
                            entry, summaries[entry.speciesId], dark,
                            onClick = { onOpenSpecies(entry.speciesId) },
                            onLongClick = { editing = entry },
                        )
                    }
                } else if (!byTaxonomy) {
                    // Time mode: year-month groups, newest first;
                    // recency order is preserved inside each group.
                    val groups = visibleSorted.groupBy { it.seenDay.take(7) }
                        .entries.sortedByDescending { it.key }
                    groups.forEach { (month, monthEntries) ->
                        item(key = "h-$month") {
                            GroupHeader(monthTitle(month), dark)
                        }
                        items(monthEntries, key = { "t-${it.id}" }) { entry ->
                            LifeListRow(
                                entry, summaries[entry.speciesId], dark,
                                onClick = { onOpenSpecies(entry.speciesId) },
                                onLongClick = { editing = entry },
                            )
                        }
                    }
                } else {
                    // Taxonomy mode: order groups in pack order,
                    // families in pack order inside each order.
                    val withSummary = visibleSorted.filter {
                        summaries[it.speciesId] != null
                    }
                    val byOrder = withSummary.groupBy {
                        summaries.getValue(it.speciesId).orderEn
                    }
                    orders.filter { byOrder.containsKey(it.en) }.forEach { order ->
                        item(key = "oh-${order.en}") {
                            GroupHeader(order.display, dark)
                        }
                        val fams = familiesByOrder[order.en] ?: emptyList()
                        val famIndex = fams.mapIndexed { i, f -> f.en to i }.toMap()
                        val byFamily = byOrder.getValue(order.en)
                            .groupBy { summaries.getValue(it.speciesId).familyEn }
                        byFamily.entries
                            .sortedBy { famIndex[it.key] ?: Int.MAX_VALUE }
                            .forEach { (familyEn, familyEntries) ->
                                val family = fams.firstOrNull { it.en == familyEn }
                                item(key = "fh-${order.en}-$familyEn") {
                                    Text(
                                        family?.display ?: familyEn,
                                        fontSize = 12.5.sp, fontWeight = FontWeight.Bold,
                                        color = BirdsColors.inkSub(dark),
                                        modifier = Modifier.padding(top = 2.dp),
                                    )
                                }
                                items(
                                    familyEntries.sortedBy {
                                        summaries.getValue(it.speciesId).scientificName
                                    },
                                    key = { "x-${it.id}" },
                                ) { entry ->
                                    LifeListRow(
                                        entry, summaries[entry.speciesId], dark,
                                        onClick = { onOpenSpecies(entry.speciesId) },
                                        onLongClick = { editing = entry },
                                    )
                                }
                            }
                    }
                }
            }
        }
    }

    editing?.let { entry ->
        LifeListEditDialog(
            entry = entry,
            speciesName = summaries[entry.speciesId]?.displayName ?: entry.speciesId,
            onDismiss = { editing = null },
            onSave = { day, location, note ->
                app.lifeList.update(entry, day, location, note)
                editing = null
            },
            onRemove = {
                app.lifeList.remove(entry.speciesId)
                editing = null
            },
        )
    }
}

@Composable
private fun GroupHeader(text: String, dark: Boolean) {
    Text(
        text,
        fontSize = 13.sp, fontWeight = FontWeight.Bold,
        color = BirdsColors.mossDeep(dark),
        modifier = Modifier.padding(top = 4.dp),
    )
}

/** One life-list row: sticker-first thumbnail, name, date + place. */
@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun LifeListRow(
    entry: LifeListEntry,
    summary: SpeciesSummary?,
    dark: Boolean,
    onClick: () -> Unit,
    onLongClick: () -> Unit,
) {
    GlassCard(
        modifier = Modifier
            .fillMaxWidth()
            .combinedClickable(onClick = onClick, onLongClick = onLongClick),
        radius = 16,
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 12.dp, vertical = 8.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            StickerView(summary?.displayImageUrl, size = 48)
            Spacer(Modifier.width(10.dp))
            Column(Modifier.weight(1f)) {
                Text(
                    summary?.displayName ?: entry.speciesId,
                    fontSize = 14.5.sp, fontWeight = FontWeight.SemiBold,
                    color = BirdsColors.ink(dark),
                    maxLines = 1, overflow = TextOverflow.Ellipsis,
                )
                Text(
                    listOfNotNull(
                        entry.seenDay,
                        entry.location?.takeIf { it.isNotBlank() },
                    ).joinToString(" · "),
                    fontSize = 11.5.sp, color = BirdsColors.inkSub(dark),
                    maxLines = 1, overflow = TextOverflow.Ellipsis,
                    modifier = Modifier.padding(top = 2.dp),
                )
                entry.note?.takeIf { it.isNotBlank() }?.let {
                    Text(
                        it,
                        fontSize = 11.5.sp, color = BirdsColors.inkSub(dark),
                        maxLines = 1, overflow = TextOverflow.Ellipsis,
                        modifier = Modifier.padding(top = 1.dp),
                    )
                }
            }
        }
    }
}

/**
 * Edit sheet for one life-list entry (shared by the detail page
 * and the list): date picker (no future dates), optional location
 * and note (≤200 chars), and 取消标记 behind a confirmation.
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun LifeListEditDialog(
    entry: LifeListEntry,
    speciesName: String,
    onDismiss: () -> Unit,
    onSave: (seenDay: String, location: String?, note: String?) -> Unit,
    onRemove: () -> Unit,
) {
    val dark = isSystemInDarkTheme()
    var seenDay by remember(entry.id) { mutableStateOf(entry.seenDay) }
    var location by remember(entry.id) { mutableStateOf(entry.location ?: "") }
    var note by remember(entry.id) { mutableStateOf(entry.note ?: "") }
    var showDatePicker by remember { mutableStateOf(false) }
    var showRemoveConfirm by remember { mutableStateOf(false) }

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(stringResource(R.string.lifelist_edit)) },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Text(
                    speciesName,
                    fontSize = 14.sp, fontWeight = FontWeight.SemiBold,
                    color = BirdsColors.ink(dark),
                )
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(
                        stringResource(R.string.lifelist_date),
                        fontSize = 13.sp, color = BirdsColors.inkSub(dark),
                        modifier = Modifier.width(72.dp),
                    )
                    TextButton(onClick = { showDatePicker = true }) {
                        Text(seenDay, color = BirdsColors.mossDeep(dark))
                    }
                }
                OutlinedTextField(
                    value = location,
                    onValueChange = { location = it },
                    label = { Text(stringResource(R.string.lifelist_location_hint)) },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth(),
                )
                OutlinedTextField(
                    value = note,
                    onValueChange = { if (it.length <= 200) note = it },
                    label = { Text(stringResource(R.string.lifelist_note_hint)) },
                    minLines = 2,
                    modifier = Modifier.fillMaxWidth(),
                )
                TextButton(onClick = { showRemoveConfirm = true }) {
                    Text(
                        stringResource(R.string.lifelist_remove),
                        color = BirdsColors.Danger,
                    )
                }
            }
        },
        confirmButton = {
            TextButton(
                onClick = {
                    onSave(
                        seenDay,
                        location.trim().ifBlank { null },
                        note.trim().ifBlank { null },
                    )
                },
            ) { Text(stringResource(R.string.save)) }
        },
        dismissButton = {
            TextButton(onClick = onDismiss) {
                Text(stringResource(R.string.cancel))
            }
        },
    )

    if (showDatePicker) {
        val todayUtcMillis = LocalDate.now()
            .atStartOfDay(ZoneOffset.UTC).toInstant().toEpochMilli()
        val pickerState = rememberDatePickerState(
            initialSelectedDateMillis = LifeListDay.date(seenDay)
                ?.atStartOfDay(ZoneOffset.UTC)?.toInstant()?.toEpochMilli(),
            selectableDates = object : SelectableDates {
                override fun isSelectableDate(utcTimeMillis: Long): Boolean =
                    utcTimeMillis <= todayUtcMillis

                override fun isSelectableYear(year: Int): Boolean =
                    year <= LocalDate.now().year
            },
        )
        DatePickerDialog(
            onDismissRequest = { showDatePicker = false },
            confirmButton = {
                TextButton(
                    onClick = {
                        pickerState.selectedDateMillis?.let { millis ->
                            seenDay = Instant.ofEpochMilli(millis)
                                .atZone(ZoneOffset.UTC).toLocalDate().toString()
                        }
                        showDatePicker = false
                    },
                ) { Text(stringResource(R.string.save)) }
            },
            dismissButton = {
                TextButton(onClick = { showDatePicker = false }) {
                    Text(stringResource(R.string.cancel))
                }
            },
        ) {
            DatePicker(state = pickerState, showModeToggle = false)
        }
    }

    if (showRemoveConfirm) {
        AlertDialog(
            onDismissRequest = { showRemoveConfirm = false },
            title = { Text(stringResource(R.string.lifelist_remove_title)) },
            text = { Text(stringResource(R.string.lifelist_remove_body)) },
            confirmButton = {
                TextButton(onClick = onRemove) {
                    Text(
                        stringResource(R.string.confirm_delete),
                        color = BirdsColors.Danger,
                    )
                }
            },
            dismissButton = {
                TextButton(onClick = { showRemoveConfirm = false }) {
                    Text(stringResource(R.string.cancel))
                }
            },
        )
    }
}

/** "yyyy-MM" group key -> a localized month title. */
private fun monthTitle(monthKey: String): String {
    val ym = try {
        YearMonth.parse(monthKey)
    } catch (e: Exception) {
        return monthKey
    }
    val pattern = if (AppLanguage.isChinese) "yyyy年M月" else "MMMM yyyy"
    return ym.format(DateTimeFormatter.ofPattern(pattern, Locale.getDefault()))
}

private fun instantOrMin(iso: String): Instant = try {
    Instant.parse(iso)
} catch (e: Exception) {
    Instant.MIN
}

/**
 * Export: write the backup JSON ({version, exportedAt, entries})
 * to a cache file and share it through the app's FileProvider —
 * the store file itself never leaves internal storage directly.
 */
private fun shareLifeListBackup(context: Context, store: LifeListStore) {
    try {
        val dir = File(context.cacheDir, "exports").apply { mkdirs() }
        val file = File(dir, "alcedo-lifelist-backup.json")
        file.writeText(store.exportJson())
        val uri = FileProvider.getUriForFile(
            context, "${context.packageName}.fileprovider", file)
        val intent = Intent(Intent.ACTION_SEND).apply {
            type = "application/json"
            putExtra(Intent.EXTRA_STREAM, uri)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        context.startActivity(Intent.createChooser(intent, null))
    } catch (e: Exception) {
        // No share target / IO failure: exporting is best-effort.
    }
}
