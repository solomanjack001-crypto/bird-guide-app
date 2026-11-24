package com.solomanjack.birds.ui

import android.text.format.DateFormat
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.KeyboardArrowDown
import androidx.compose.material.icons.filled.Search
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.platform.LocalContext
import com.bumptech.glide.Glide
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.solomanjack.birds.BirdsApp
import com.solomanjack.birds.R
import com.solomanjack.birds.data.FamilyInfo
import com.solomanjack.birds.data.OrderInfo
import com.solomanjack.birds.data.SpeciesSummary
import com.solomanjack.birds.theme.BirdsColors
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.util.Calendar
import java.util.Locale

/**
 * 图鉴 — sidebar redesign mirroring iOS GuideView (2026-11-20 spec):
 * a 106dp left rail lists all orders; the right pane shows the
 * selected order's family cards expanding inline to species rows.
 * Searching swaps the pane to cross-order 目/科/种 results.
 */
@Composable
fun GuideScreen(app: BirdsApp, onOpenSpecies: (String) -> Unit) {
    val repo = remember { app.repository() }
    val scope = rememberCoroutineScope()
    val dark = isSystemInDarkTheme()

    var orders by remember { mutableStateOf<List<OrderInfo>>(emptyList()) }
    var selectedOrderEn by rememberSaveable { mutableStateOf<String?>(null) }
    var families by remember { mutableStateOf<List<FamilyInfo>>(emptyList()) }
    val selectedOrder: OrderInfo? =
        orders.firstOrNull { it.en == selectedOrderEn } ?: orders.firstOrNull()
    var expanded by rememberSaveable { mutableStateOf<String?>(null) }
    val familySpecies = remember { mutableStateMapOf<String, List<SpeciesSummary>>() }
    val showAll = remember { mutableStateMapOf<String, Boolean>() }
    var allFamilies by remember { mutableStateOf<List<Pair<OrderInfo, FamilyInfo>>>(emptyList()) }

    // Life-list membership for the ✓ cell badges （见过清单， P1):
    // a Set lookup per row, rebuilt only when the list changes.
    val lifeEntries by app.lifeList.entries.collectAsState()
    val seenIds = remember(lifeEntries) {
        lifeEntries.mapTo(HashSet()) { it.speciesId }
    }

    var query by rememberSaveable { mutableStateOf("") }
    var orderHits by remember { mutableStateOf<List<OrderInfo>>(emptyList()) }
    var familyHits by remember { mutableStateOf<List<Pair<OrderInfo, FamilyInfo>>>(emptyList()) }
    var speciesHits by remember { mutableStateOf<List<SpeciesSummary>>(emptyList()) }
    val searching = query.isNotBlank()
    val hitCount = orderHits.size + familyHits.size + speciesHits.size

    val railState = rememberLazyListState()
    val railScrolled by remember {
        derivedStateOf {
            railState.firstVisibleItemIndex > 0 || railState.firstVisibleItemScrollOffset > 12
        }
    }

    val context = LocalContext.current
    fun loadSpecies(familyEn: String) {
        if (familySpecies[familyEn] != null) return
        scope.launch {
            val list = withContext(Dispatchers.IO) {
                repo.speciesByFamily(familyEn, 5000)
            }
            familySpecies[familyEn] = list
            // Proactively warm the image cache for this family (泉
            // 2026-11-20): switching category should not leave rows
            // blank while their images trickle in one by one. The
            // prefetch follows the display chain (own-sticker thumb,
            // else first photo) — exactly what the rows will load.
            val glide = Glide.with(context.applicationContext)
            list.take(60).forEach { sp ->
                sp.displayThumbUrl?.let {
                    glide.load(it).preload(168, 168)
                }
            }
        }
    }

    fun selectOrder(order: OrderInfo, expandFamily: String? = null, scrollRail: Boolean = false) {
        selectedOrderEn = order.en
        expanded = expandFamily
        if (scrollRail) {
            val idx = orders.indexOfFirst { it.en == order.en }
            if (idx >= 0) scope.launch { railState.animateScrollToItem(idx) }
        }
    }

    LaunchedEffect(Unit) {
        orders = withContext(Dispatchers.IO) { repo.orders() }
    }

    // Load the selected order's families whenever the selection (or its
    // restoration after navigation) changes. A restored expansion is kept
    // when it belongs to this order; otherwise the first family opens.
    LaunchedEffect(selectedOrder?.en) {
        val order = selectedOrder ?: return@LaunchedEffect
        val fams = withContext(Dispatchers.IO) { repo.families(order.en) }
        families = fams
        val open = expanded?.takeIf { en -> fams.any { it.en == en } }
            ?: fams.firstOrNull()?.en
        expanded = open
        if (open != null) loadSpecies(open)
    }

    LaunchedEffect(query) {
        val q = query.trim()
        if (q.isEmpty()) {
            orderHits = emptyList(); familyHits = emptyList(); speciesHits = emptyList()
            return@LaunchedEffect
        }
        if (allFamilies.isEmpty() && orders.isNotEmpty()) {
            val all = withContext(Dispatchers.IO) {
                orders.flatMap { o -> repo.families(o.en).map { f -> o to f } }
            }
            allFamilies = all
        }
        val lower = q.lowercase()
        orderHits = orders.filter {
            it.en.lowercase().contains(lower) || (it.zh?.contains(q) == true)
        }
        familyHits = allFamilies.filter { (_, f) ->
            f.en.lowercase().contains(lower) || (f.zh?.contains(q) == true)
        }
        speciesHits = withContext(Dispatchers.IO) { repo.search(q) }
    }

    val eyebrow = remember {
        val pattern = DateFormat.getBestDateTimePattern(Locale.getDefault(), "MMMMdEEEE")
        java.text.SimpleDateFormat(pattern, Locale.getDefault()).format(Calendar.getInstance().time)
    }

    Column(Modifier.fillMaxSize()) {
        // Header: eyebrow + title + glass search field.
        Column(Modifier.padding(horizontal = 24.dp)) {
            Text(
                eyebrow,
                fontSize = 12.sp, fontWeight = FontWeight.SemiBold,
                letterSpacing = 1.sp, color = BirdsColors.moss(dark),
                modifier = Modifier.padding(top = 14.dp),
            )
            Text(
                stringResource(R.string.tab_guide),
                fontSize = 28.sp, fontWeight = FontWeight.Bold,
                color = BirdsColors.ink(dark),
                modifier = Modifier.padding(top = 3.dp),
            )
            GlassCard(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 16.dp, bottom = 12.dp),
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
                                        stringResource(R.string.search_pill),
                                        fontSize = 14.sp, color = BirdsColors.inkSub(dark),
                                    )
                                }
                                inner()
                            }
                        },
                    )
                    if (query.isNotEmpty()) {
                        Icon(
                            Icons.Filled.Close, contentDescription = null,
                            tint = BirdsColors.inkSub(dark),
                            modifier = Modifier
                                .size(18.dp)
                                .clickable { query = "" },
                        )
                    }
                }
            }
        }
        Box(
            Modifier
                .fillMaxWidth()
                .height(1.dp)
                .background(BirdsColors.hairline(dark))
        )

        Row(Modifier.fillMaxSize()) {
            // ---- Left order rail (106dp) ----
            Column(
                Modifier
                    .width(106.dp)
                    .fillMaxHeight()
                    .background(BirdsColors.sideRail(dark))
            ) {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(34.dp),
                    horizontalArrangement = Arrangement.Center,
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Text(
                        stringResource(R.string.guide_orders_cap),
                        fontSize = 10.sp, fontWeight = FontWeight.Bold,
                        color = BirdsColors.inkSub(dark),
                    )
                    Spacer(Modifier.width(4.dp))
                    Text(
                        "${orders.size}",
                        fontSize = 10.5.sp, fontWeight = FontWeight.Bold,
                        color = BirdsColors.moss(dark),
                    )
                }
                Box(
                    Modifier
                        .fillMaxWidth()
                        .height(1.dp)
                        .background(BirdsColors.hairline(dark))
                )
                LazyColumn(
                    state = railState,
                    modifier = Modifier.weight(1f),
                    contentPadding = PaddingValues(vertical = 6.dp),
                ) {
                    items(orders, key = { it.en }) { order ->
                        val selected = selectedOrder?.en == order.en
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .heightIn(min = 54.dp)
                                .then(
                                    if (selected) Modifier.background(
                                        BirdsColors.paperTop(dark),
                                        RoundedCornerShape(topEnd = 12.dp, bottomEnd = 12.dp),
                                    ) else Modifier
                                )
                                .clickable { selectOrder(order) },
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Box(
                                Modifier
                                    .width(3.dp)
                                    .height(36.dp)
                                    .background(
                                        if (selected) BirdsColors.moss(dark)
                                        else BirdsColors.sideRail(dark)
                                    )
                            )
                            Column(Modifier.padding(start = 8.dp)) {
                                Text(
                                    order.display,
                                    fontSize = 12.sp,
                                    fontWeight = if (selected) FontWeight.Bold else FontWeight.SemiBold,
                                    color = if (selected) BirdsColors.mossDeep(dark)
                                    else BirdsColors.ink(dark).copy(alpha = 0.75f),
                                    maxLines = 1, overflow = TextOverflow.Ellipsis,
                                )
                                Text(
                                    pluralStringResource(R.plurals.count_species, order.speciesCount, order.speciesCount),
                                    fontSize = 10.sp,
                                    fontWeight = if (selected) FontWeight.Bold else FontWeight.Normal,
                                    color = if (selected) BirdsColors.moss(dark)
                                    else BirdsColors.inkSub(dark),
                                )
                            }
                        }
                    }
                }
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(26.dp),
                    contentAlignment = Alignment.Center,
                ) {
                    if (!railScrolled) {
                        Text(
                            stringResource(R.string.guide_scroll_tip, orders.size),
                            fontSize = 9.sp, fontWeight = FontWeight.SemiBold,
                            color = BirdsColors.inkSub(dark),
                        )
                    }
                }
            }

            // ---- Right pane ----
            Column(Modifier.fillMaxSize()) {
                // Cap: current order / search results.
                Column(
                    Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 15.dp)
                        .padding(top = 13.dp, bottom = 11.dp)
                ) {
                    Row(verticalAlignment = Alignment.Bottom) {
                        Text(
                            if (searching) stringResource(R.string.search_results)
                            else selectedOrder?.display ?: "",
                            fontSize = 16.sp, fontWeight = FontWeight.Bold,
                            color = BirdsColors.ink(dark),
                            maxLines = 1, overflow = TextOverflow.Ellipsis,
                            modifier = Modifier.weight(1f),
                        )
                        Text(
                            if (searching) stringResource(R.string.search_count, hitCount)
                            else stringResource(
                                R.string.guide_fam_species,
                                families.size, selectedOrder?.speciesCount ?: 0,
                            ),
                            fontSize = 10.5.sp, fontWeight = FontWeight.Bold,
                            color = BirdsColors.moss(dark),
                        )
                    }
                    Text(
                        if (searching) query.trim()
                        else selectedOrder?.let { if (it.display == it.en) it.zh ?: "" else it.en } ?: "",
                        fontSize = 10.sp, color = BirdsColors.inkSub(dark),
                        maxLines = 1, overflow = TextOverflow.Ellipsis,
                        modifier = Modifier.padding(top = 4.dp),
                    )
                }
                Box(
                    Modifier
                        .fillMaxWidth()
                        .height(1.dp)
                        .background(BirdsColors.hairline(dark))
                )

                LazyColumn(
                    modifier = Modifier.fillMaxSize(),
                    contentPadding = PaddingValues(horizontal = 13.dp, vertical = 13.dp),
                    verticalArrangement = Arrangement.spacedBy(10.dp),
                ) {
                    if (searching) {
                        if (hitCount == 0) {
                            item {
                                Text(
                                    stringResource(R.string.search_no_results),
                                    fontSize = 12.sp, color = BirdsColors.inkSub(dark),
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .padding(top = 40.dp),
                                )
                            }
                        }
                        if (hitCount > 0) {
                            item(key = "search-hint") {
                                Text(
                                    stringResource(R.string.search_hint),
                                    fontSize = 11.sp, color = BirdsColors.inkSub(dark),
                                    modifier = Modifier.padding(horizontal = 2.dp),
                                )
                            }
                        }
                        items(orderHits, key = { "o-${it.en}" }) { order ->
                            GuideHitRow(
                                tag = stringResource(R.string.tag_order),
                                title = order.display, sub = order.en, imageUrl = null,
                                dark = dark,
                            ) {
                                query = ""
                                selectOrder(order, scrollRail = true)
                            }
                        }
                        items(familyHits, key = { "f-${it.second.en}" }) { (order, family) ->
                            GuideHitRow(
                                tag = stringResource(R.string.tag_family),
                                title = family.display,
                                sub = "${family.en} · " + pluralStringResource(R.plurals.count_species, family.speciesCount, family.speciesCount),
                                imageUrl = null,
                                dark = dark,
                            ) {
                                query = ""
                                selectOrder(order, expandFamily = family.en, scrollRail = true)
                            }
                        }
                        items(speciesHits, key = { "s-${it.id}" }) { sp ->
                            GuideHitRow(
                                tag = stringResource(R.string.tag_species),
                                title = sp.displayName, sub = sp.scientificName,
                                imageUrl = sp.displayImageUrl, dark = dark,
                                seen = seenIds.contains(sp.id),
                            ) { onOpenSpecies(sp.id) }
                        }
                        return@LazyColumn
                    }

                    families.forEach { family ->
                        item(key = "fam-${family.en}") {
                            val open = expanded == family.en
                            Column(
                                Modifier
                                    .fillMaxWidth()
                                    .background(
                                        BirdsColors.card(dark),
                                        RoundedCornerShape(14.dp),
                                    )
                                    .border(
                                        1.dp, BirdsColors.hairline(dark),
                                        RoundedCornerShape(14.dp),
                                    )
                                    .clip(RoundedCornerShape(14.dp))
                            ) {
                                Row(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .clickable {
                                            val opening = expanded != family.en
                                            expanded = if (opening) family.en else null
                                            if (opening) loadSpecies(family.en)
                                        }
                                        .padding(horizontal = 13.dp, vertical = 12.dp),
                                    verticalAlignment = Alignment.CenterVertically,
                                ) {
                                    Column(Modifier.weight(1f)) {
                                        Text(
                                            family.display,
                                            fontSize = 14.sp, fontWeight = FontWeight.Bold,
                                            color = BirdsColors.ink(dark),
                                            maxLines = 1, overflow = TextOverflow.Ellipsis,
                                        )
                                        Text(
                                            "${family.en} · " + pluralStringResource(R.plurals.count_species, family.speciesCount, family.speciesCount),
                                            fontSize = 10.5.sp, color = BirdsColors.inkSub(dark),
                                            maxLines = 1, overflow = TextOverflow.Ellipsis,
                                            modifier = Modifier.padding(top = 3.dp),
                                        )
                                    }
                                    Box(
                                        modifier = Modifier
                                            .background(
                                                BirdsColors.mossTint(dark), CircleShape
                                            )
                                            .padding(horizontal = 7.dp, vertical = 3.dp),
                                        contentAlignment = Alignment.Center,
                                    ) {
                                        Text(
                                            "${family.speciesCount}",
                                            fontSize = 10.sp, fontWeight = FontWeight.Bold,
                                            color = BirdsColors.moss(dark),
                                        )
                                    }
                                    Spacer(Modifier.width(10.dp))
                                    Icon(
                                        Icons.Filled.KeyboardArrowDown,
                                        contentDescription = null,
                                        tint = BirdsColors.inkSub(dark),
                                        modifier = Modifier
                                            .size(18.dp)
                                            .rotate(if (open) 180f else 0f),
                                    )
                                }
                                if (open) {
                                    Box(
                                        Modifier
                                            .fillMaxWidth()
                                            .height(1.dp)
                                            .background(BirdsColors.hairline(dark))
                                    )
                                    val list = familySpecies[family.en] ?: emptyList()
                                    val shown =
                                        if (showAll[family.en] == true) list
                                        else list.take(50)
                                    shown.forEach { sp ->
                                        GuideSpeciesRow(
                                            sp, dark,
                                            seen = seenIds.contains(sp.id),
                                        ) { onOpenSpecies(sp.id) }
                                    }
                                    if (list.size > shown.size) {
                                        Text(
                                            stringResource(
                                                R.string.guide_more,
                                                family.speciesCount - shown.size,
                                            ),
                                            fontSize = 10.5.sp,
                                            color = BirdsColors.inkSub(dark),
                                            modifier = Modifier
                                                .fillMaxWidth()
                                                .clickable { showAll[family.en] = true }
                                                .padding(horizontal = 13.dp, vertical = 10.dp),
                                        )
                                    }
                                    Spacer(Modifier.height(4.dp))
                                }
                            }
                        }
                    }
                    item(key = "endcap") {
                        val order = selectedOrder
                        if (order != null) {
                            Text(
                                stringResource(
                                    R.string.guide_endcap, families.size, order.speciesCount
                                ),
                                fontSize = 10.5.sp, color = BirdsColors.inkSub(dark),
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .padding(top = 3.dp),
                            )
                        }
                    }
                }
            }
        }
    }
}

/** Slim species row inside an expanded family card (spec: 38dp sticker). */
@Composable
private fun GuideSpeciesRow(
    sp: SpeciesSummary,
    dark: Boolean,
    seen: Boolean = false,
    onClick: () -> Unit,
) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clickable(onClick = onClick)
            .padding(horizontal = 13.dp, vertical = 8.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Box {
            StickerView(sp.displayImageUrl, 38)
            if (seen) {
                SeenBadge(
                    Modifier
                        .align(Alignment.BottomEnd)
                        .offset(2.dp, 2.dp),
                    discSize = 13,
                )
            }
        }
        Spacer(Modifier.width(9.dp))
        Column(Modifier.weight(1f)) {
            Text(
                sp.displayName,
                fontSize = 12.5.sp, fontWeight = FontWeight.Bold,
                color = BirdsColors.ink(dark),
                maxLines = 1, overflow = TextOverflow.Ellipsis,
            )
            Text(
                sp.scientificName,
                fontSize = 10.sp, fontStyle = FontStyle.Italic,
                color = BirdsColors.inkSub(dark),
                maxLines = 1, overflow = TextOverflow.Ellipsis,
            )
        }
        if (sp.displayCallCount > 0) {
            Text(
                pluralStringResource(R.plurals.guide_recordings, sp.displayCallCount, sp.displayCallCount),
                fontSize = 9.5.sp, color = BirdsColors.inkSub(dark),
            )
        }
    }
}

/** Search hit row with a 目/科/种 tag (display thumb for species). */
@Composable
private fun GuideHitRow(
    tag: String,
    title: String,
    sub: String,
    imageUrl: String?,
    dark: Boolean,
    seen: Boolean = false,
    onClick: () -> Unit,
) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .background(BirdsColors.card(dark), RoundedCornerShape(12.dp))
            .border(1.dp, BirdsColors.hairline(dark), RoundedCornerShape(12.dp))
            .clickable(onClick = onClick)
            .padding(horizontal = 12.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        if (imageUrl != null) {
            Box {
                StickerView(imageUrl, 38)
                if (seen) {
                    SeenBadge(
                        Modifier
                            .align(Alignment.BottomEnd)
                            .offset(2.dp, 2.dp),
                        discSize = 13,
                    )
                }
            }
        } else {
            Box(
                modifier = Modifier
                    .size(38.dp)
                    .background(BirdsColors.mossTint(dark), RoundedCornerShape(10.dp)),
                contentAlignment = Alignment.Center,
            ) {
                Text(
                    tag, fontSize = 13.sp, fontWeight = FontWeight.Bold,
                    color = BirdsColors.mossDeep(dark),
                )
            }
        }
        Spacer(Modifier.width(9.dp))
        Column(Modifier.weight(1f)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Box(
                    modifier = Modifier
                        .background(BirdsColors.mossTint(dark), RoundedCornerShape(5.dp))
                        .padding(horizontal = 5.dp, vertical = 1.dp),
                    contentAlignment = Alignment.Center,
                ) {
                    Text(
                        tag, fontSize = 9.sp, fontWeight = FontWeight.Bold,
                        color = BirdsColors.moss(dark),
                    )
                }
                Spacer(Modifier.width(5.dp))
                Text(
                    title, fontSize = 12.5.sp, fontWeight = FontWeight.Bold,
                    color = BirdsColors.ink(dark),
                    maxLines = 1, overflow = TextOverflow.Ellipsis,
                )
            }
            Text(
                sub, fontSize = 10.sp, fontStyle = FontStyle.Italic,
                color = BirdsColors.inkSub(dark),
                maxLines = 1, overflow = TextOverflow.Ellipsis,
            )
        }
    }
}
