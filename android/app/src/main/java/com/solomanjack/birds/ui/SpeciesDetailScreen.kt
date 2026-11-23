package com.solomanjack.birds.ui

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
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.ArrowBack
import androidx.compose.material.icons.filled.Favorite
import androidx.compose.material.icons.filled.FavoriteBorder
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import com.bumptech.glide.Glide
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.solomanjack.birds.BirdsApp
import com.solomanjack.birds.R
import com.solomanjack.birds.data.AppLanguage
import com.solomanjack.birds.data.BirdCall
import com.solomanjack.birds.data.SpeciesSummary
import com.solomanjack.birds.data.BirdPhoto
import com.solomanjack.birds.data.BirdsApi
import com.solomanjack.birds.data.FavoritesStore
import com.solomanjack.birds.data.FreeTier
import com.solomanjack.birds.data.NotesZh
import com.solomanjack.birds.data.SpeciesDetail
import com.solomanjack.birds.theme.BirdsColors
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

@Composable
fun SpeciesDetailScreen(app: BirdsApp, speciesId: String, onBack: () -> Unit, onOpenPlayer: (BirdCall, SpeciesSummary) -> Unit) {
    val repo = remember { app.repository() }
    val player = app.audioPlayer
    val context = LocalContext.current
    val favorites = remember { FavoritesStore(context) }
    val scope = rememberCoroutineScope()
    val dark = isSystemInDarkTheme()

    var detail by remember { mutableStateOf<SpeciesDetail?>(null) }
    var notes by remember { mutableStateOf<NotesZh?>(null) }
    var picks by remember { mutableStateOf<List<BirdCall>>(emptyList()) }
    var photos by remember { mutableStateOf<List<BirdPhoto>>(emptyList()) }
    var allCalls by remember { mutableStateOf<List<BirdCall>?>(null) }
    var loadingAll by remember { mutableStateOf(false) }
    var isFav by remember { mutableStateOf(false) }
    // Display pagination (泉 2026-11-20): show the picks first,
    // then reveal 50 more per "load more" tap — species with
    // thousands of recordings never dump the whole list.
    var displayCount by remember(speciesId) { mutableIntStateOf(10) }
    // Full-screen photo viewer (泉 2026-11-20): tap a gallery
    // slide to open it large; null = closed.
    var viewerIndex by remember { mutableStateOf<Int?>(null) }
    // Paywall gate （付费墙第一期，泉 2026-11-22): non-free species
    // stay locked until the full version is bought — the gallery
    // collapses to ONE preview image (display chain: our own
    // sticker, else the first photo, else the silhouette; 泉
    // 2026-11-23), recordings are replaced by the lock card,
    // and nothing here may hand a recording to the player.
    val unlocked by app.entitlements.unlocked.collectAsState()
    val locked = !FreeTier.isFree(speciesId) && !unlocked
    val galleryPhotos = if (locked) emptyList() else photos
    var showPaywall by remember { mutableStateOf(false) }
    // Page-scoped playback （泉 2026-11-20): leaving this species
    // page pauses its recording — except when heading into the
    // full player, which is the same playback session continued.
    var leavingForPlayer by remember { mutableStateOf(false) }
    DisposableEffect(Unit) {
        onDispose {
            if (!leavingForPlayer &&
                player.nowPlaying.value?.speciesId == speciesId
            ) {
                player.pause()
            }
        }
    }

    suspend fun loadAllCalls() {
        loadingAll = true
        val merged = withContext(Dispatchers.IO) {
            val remote = try {
                BirdsApi.remoteCalls(speciesId)
            } catch (e: Exception) {
                emptyList()
            }
            val packXc = picks.mapNotNull {
                it.pageUrl?.trimEnd('/')?.substringAfterLast('/')
            }.toSet()
            val extra = remote.filter { rc ->
                val xc = rc.pageUrl?.trimEnd('/')?.substringAfterLast('/')
                xc == null || xc !in packXc
            }
            (picks + extra).take(500)
        }
        allCalls = merged
        loadingAll = false
    }

    LaunchedEffect(speciesId) {
        isFav = favorites.contains(speciesId)
        val d = withContext(Dispatchers.IO) {
            val det = repo.detail(speciesId)
            picks = repo.calls(speciesId)
            photos = repo.photos(speciesId)
            notes = if (AppLanguage.isChinese) repo.notesZh(speciesId) else null
            det
        }
        detail = d
        // Proactively fetch the full recording list too, instead of
        // waiting for a tap on "all recordings". Skipped while
        // locked: the recordings section is gated off entirely.
        if (d != null && !locked && d.summary.xcCount > picks.size) {
            loadAllCalls()
        }
    }

    // Section labels hoisted into the composable body: stringResource()
    // needs a @Composable context, and the LazyColumn content scope is
    // not one — computing morph/eco label lists down there fails to
    // compile. The lists below reference these precomputed labels.
    val beakLengthLabel = stringResource(R.string.beak_length)
    val beakWidthLabel = stringResource(R.string.beak_width)
    val beakDepthLabel = stringResource(R.string.beak_depth)
    val tailLengthLabel = stringResource(R.string.tail_length)
    val tarsusLengthLabel = stringResource(R.string.tarsus_length)
    val handWingIndexLabel = stringResource(R.string.hand_wing_index)
    val ecoDietLabel = stringResource(R.string.eco_diet)
    val habitatResLabel = stringResource(R.string.habitat)
    val ecoLifestyleLabel = stringResource(R.string.eco_lifestyle)
    val ecoRangeLabel = stringResource(R.string.eco_range)
    val ecoSpreadLabel = stringResource(R.string.eco_spread)

    LazyColumn(
        modifier = Modifier.fillMaxSize(),
        contentPadding = PaddingValues(start = 24.dp, end = 24.dp, bottom = 24.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        // Top bar: 40dp glass circles (iOS: back 16pt semibold, heart 17pt).
        item {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 8.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                GlassCircleButton(onClick = onBack) {
                    Icon(
                        Icons.Filled.ArrowBack, contentDescription = null,
                        tint = BirdsColors.ink(dark), modifier = Modifier.size(20.dp),
                    )
                }
                Spacer(Modifier.weight(1f))
                GlassCircleButton(onClick = { isFav = favorites.toggle(speciesId) }) {
                    Icon(
                        if (isFav) Icons.Filled.Favorite else Icons.Filled.FavoriteBorder,
                        contentDescription = null,
                        tint = if (isFav) BirdsColors.Heart else BirdsColors.inkSub(dark),
                        modifier = Modifier.size(20.dp),
                    )
                }
            }
        }

        val d = detail
        if (d == null) {
            item { Text("…", color = BirdsColors.inkSub(dark)) }
            return@LazyColumn
        }
        val sp = d.summary

        // Hero card (radius 30): gallery + centered header block.
        item {
            GlassCard(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 10.dp),
                radius = 30,
            ) {
                Column(Modifier.fillMaxWidth()) {
                    if (locked) {
                        // Locked preview: exactly one image via the
                        // display chain, not tappable — the full
                        // gallery is full-version content.
                        Box(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(vertical = 18.dp),
                            contentAlignment = Alignment.Center,
                        ) {
                            CutoutImage(sp.displayImageUrl, height = 190)
                        }
                    } else if (galleryPhotos.isEmpty()) {
                        // No photos: the chain's head (our own
                        // sticker when we have one, else the
                        // silhouette placeholder) stands alone.
                        Box(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(vertical = 18.dp)
                                .clickable(enabled = sp.stickerUrl != null) { viewerIndex = 0 },
                            contentAlignment = Alignment.Center,
                        ) {
                            CutoutImage(sp.displayImageUrl, height = 190)
                        }
                    } else {
                        // Gallery (iOS parity): real photos first,
                        // our own sticker as the final slide — only
                        // when this species has one.
                        val slideCount =
                            galleryPhotos.size + if (sp.stickerUrl != null) 1 else 0
                        val pagerState = rememberPagerState { slideCount }
                        Box(Modifier.fillMaxWidth()) {
                            HorizontalPager(
                                state = pagerState,
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .height(236.dp)
                                    .clip(RoundedCornerShape(topStart = 30.dp, topEnd = 30.dp)),
                            ) { page ->
                                if (page < galleryPhotos.size) {
                                    GlideImage(
                                        model = galleryPhotos[page].url,
                                        contentDescription = null,
                                        modifier = Modifier
                                            .fillMaxSize()
                                            .clickable { viewerIndex = page },
                                        contentScale = ContentScale.Crop,
                                        seed = galleryPhotos[page].url,
                                        placeholderRatio = 0.70f,
                                        showRetry = true,
                                    )
                                } else {
                                    Box(
                                        modifier = Modifier
                                            .fillMaxSize()
                                            .clickable { viewerIndex = page },
                                        contentAlignment = Alignment.Center,
                                    ) {
                                        CutoutImage(sp.stickerUrl, height = 190)
                                    }
                                }
                            }
                            Text(
                                "${pagerState.currentPage + 1} / $slideCount",
                                fontSize = 10.sp, fontWeight = FontWeight.SemiBold,
                                color = Color.White,
                                modifier = Modifier
                                    .align(Alignment.BottomEnd)
                                    .padding(12.dp)
                                    .background(
                                        Color.Black.copy(alpha = 0.45f),
                                        RoundedCornerShape(percent = 50),
                                    )
                                    .padding(horizontal = 8.dp, vertical = 3.dp),
                            )
                        }
                        val cur = pagerState.currentPage
                        if (cur < galleryPhotos.size) {
                            val parts = galleryPhotos[cur].creditParts
                            Text(
                                if (parts.isEmpty()) stringResource(R.string.photo)
                                else "${stringResource(R.string.photo)} \u00B7 $parts",
                                fontSize = 10.sp,
                                color = BirdsColors.inkSub(dark).copy(alpha = 0.75f),
                                maxLines = 1, overflow = TextOverflow.Ellipsis,
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .padding(start = 20.dp, end = 20.dp, top = 10.dp),
                                textAlign = androidx.compose.ui.text.style.TextAlign.Center,
                            )
                        }
                    }
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(start = 20.dp, end = 20.dp, top = 16.dp, bottom = 20.dp),
                        horizontalAlignment = Alignment.CenterHorizontally,
                    ) {
                        Text(
                            sp.displayName,
                            fontSize = 26.sp, fontWeight = FontWeight.Bold,
                            color = BirdsColors.ink(dark),
                            maxLines = 1, overflow = TextOverflow.Ellipsis,
                        )
                        Text(
                            sp.scientificName,
                            fontSize = 12.5.sp, fontStyle = FontStyle.Italic,
                            color = BirdsColors.inkSub(dark),
                            modifier = Modifier.padding(top = 2.dp),
                        )
                        Row(
                            modifier = Modifier.padding(top = 10.dp),
                            horizontalArrangement = Arrangement.spacedBy(8.dp),
                        ) {
                            d.iucn?.let { TintPill(iucnLabelText(it), BirdsColors.iucn(it)) }
                            TintPill("${sp.orderDisplay} · ${sp.familyDisplay}", BirdsColors.mossDeep(dark))
                            d.chinaProtection?.let {
                                TintPill(protectionLabel(it), BirdsColors.mossDeep(dark))
                            }
                        }
                    }
                }
            }
        }

        // Paywall: lock card directly under the gallery while locked.
        if (locked) {
            item {
                MediaLockedCard(
                    onUnlock = { showPaywall = true },
                    modifier = Modifier.padding(top = 10.dp),
                )
            }
        }

        // AVONET trait row: one glass card, four cells (iOS avonetGrid).
        item {
            GlassCard(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 10.dp),
                radius = 20,
            ) {
                val cells = listOf(
                    formatMass(d.massG) to stringResource(R.string.weight),
                    (d.wingMm?.let { "%.0f mm".format(it) } ?: "—") to stringResource(R.string.wing_length),
                    habitatLabel(d.habitat) to stringResource(R.string.habitat),
                    migrationLabel(d.migration) to stringResource(R.string.migration),
                )
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    cells.forEachIndexed { i, (value, label) ->
                        if (i > 0) {
                            Box(
                                Modifier
                                    .width(1.dp)
                                    .height(26.dp)
                                    .background(BirdsColors.hairline(dark))
                            )
                        }
                        Column(
                            modifier = Modifier
                                .weight(1f)
                                .padding(horizontal = 6.dp, vertical = 11.dp),
                        ) {
                            Text(
                                value,
                                fontSize = 14.sp, fontWeight = FontWeight.Bold,
                                color = BirdsColors.ink(dark),
                                maxLines = 1, overflow = TextOverflow.Ellipsis,
                            )
                            Text(
                                label,
                                fontSize = 10.5.sp, color = BirdsColors.inkSub(dark),
                                modifier = Modifier.padding(top = 2.dp),
                            )
                        }
                    }
                }
            }
        }

        // Morphometrics （形态数据）: beak / tail / tarsus / hand-wing index.
        val morphCells = listOfNotNull(
            d.beakCulmenMm?.let { "%.0f mm".format(it) to beakLengthLabel },
            d.beakWidthMm?.let { "%.1f mm".format(it) to beakWidthLabel },
            d.beakDepthMm?.let { "%.1f mm".format(it) to beakDepthLabel },
            d.tailMm?.let { "%.0f mm".format(it) to tailLengthLabel },
            d.tarsusMm?.let { "%.0f mm".format(it) to tarsusLengthLabel },
            d.handWingIndex?.let { "%.1f".format(it) to handWingIndexLabel },
        )
        if (morphCells.size >= 2) {
            item {
                SectionTitle(stringResource(R.string.morph_title), Modifier.padding(top = 12.dp))
            }
            item {
                GlassCard(Modifier.fillMaxWidth(), radius = 20) {
                    Column(Modifier.fillMaxWidth()) {
                        morphCells.chunked(3).forEach { rowCells ->
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                rowCells.forEachIndexed { i, (value, label) ->
                                    if (i > 0) {
                                        Box(
                                            Modifier
                                                .width(1.dp)
                                                .height(26.dp)
                                                .background(BirdsColors.hairline(dark))
                                        )
                                    }
                                    MorphCell(value, label, dark, Modifier.weight(1f))
                                }
                                repeat(3 - rowCells.size) { Spacer(Modifier.weight(1f)) }
                            }
                        }
                    }
                }
            }
        }

        // Field-ID notes, Chinese UI only (as on iOS).
        val n = notes
        if (AppLanguage.isChinese && d.hasNotesZh && n != null) {
            item {
                SectionTitle(stringResource(R.string.notes_title), Modifier.padding(top = 12.dp))
            }
            item {
                GlassCard(Modifier.fillMaxWidth(), radius = 20) {
                    Column(
                        Modifier
                            .fillMaxWidth()
                            .padding(14.dp),
                        verticalArrangement = Arrangement.spacedBy(6.dp),
                    ) {
                        n.impression?.takeIf { it.isNotBlank() }?.let {
                            Text(it, fontSize = 13.5.sp, color = BirdsColors.ink(dark), lineHeight = 20.sp)
                        }
                        n.marks.forEach { mark ->
                            Text("· $mark", fontSize = 12.5.sp, color = BirdsColors.inkSub(dark), lineHeight = 18.sp)
                        }
                        n.sexAge?.takeIf { it.isNotBlank() }?.let {
                            Text(it, fontSize = 12.5.sp, color = BirdsColors.inkSub(dark), lineHeight = 18.sp)
                        }
                        n.funFact?.takeIf { it.isNotBlank() }?.let {
                            Text(it, fontSize = 12.5.sp, color = BirdsColors.inkSub(dark), lineHeight = 18.sp)
                        }
                    }
                }
            }
        }

        // Eco profile （生态名片）: templated intro + fact rows (iOS parity).
        val ecoRows = listOfNotNull(
            d.dietText?.let { ecoDietLabel to it },
            d.habitatText?.let { habitatResLabel to it },
            d.lifestyleText?.let { ecoLifestyleLabel to it },
            d.realmText?.let { ecoRangeLabel to it },
            d.spreadNote?.let { ecoSpreadLabel to it },
        )
        if (d.ecoIntro != null || ecoRows.isNotEmpty()) {
            item {
                SectionTitle(stringResource(R.string.eco_title), Modifier.padding(top = 12.dp))
            }
            item {
                GlassCard(Modifier.fillMaxWidth(), radius = 20) {
                    Column(
                        Modifier
                            .fillMaxWidth()
                            .padding(14.dp),
                        verticalArrangement = Arrangement.spacedBy(6.dp),
                    ) {
                        d.ecoIntro?.let {
                            Text(it, fontSize = 13.5.sp, color = BirdsColors.ink(dark), lineHeight = 20.sp)
                        }
                        ecoRows.forEach { (label, value) ->
                            Row {
                                Text(
                                    label, fontSize = 12.5.sp, color = BirdsColors.inkSub(dark),
                                    modifier = Modifier.width(64.dp),
                                )
                                Text(value, fontSize = 12.5.sp, color = BirdsColors.ink(dark), lineHeight = 18.sp)
                            }
                        }
                    }
                }
            }
        }

        d.rangeDisplay?.takeIf { it.isNotBlank() }?.let { range ->
            item {
                SectionTitle(stringResource(R.string.range_title), Modifier.padding(top = 12.dp))
            }
            item {
                GlassCard(Modifier.fillMaxWidth(), radius = 20) {
                    Text(
                        range,
                        fontSize = 13.5.sp, color = BirdsColors.inkSub(dark), lineHeight = 20.sp,
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(14.dp),
                    )
                }
            }
        }

        // Subspecies （亚种）: trinomial + authority + range prose.
        if (d.subspecies.isNotEmpty()) {
            item {
                SectionTitle(stringResource(R.string.subspecies_title), Modifier.padding(top = 12.dp))
            }
            item {
                var showAllSub by remember(d.summary.id) { mutableStateOf(false) }
                val shownSub = if (showAllSub) d.subspecies else d.subspecies.take(8)
                GlassCard(Modifier.fillMaxWidth(), radius = 20) {
                    Column(
                        Modifier
                            .fillMaxWidth()
                            .padding(14.dp),
                        verticalArrangement = Arrangement.spacedBy(8.dp),
                    ) {
                        shownSub.forEach { sub ->
                            Column {
                                Row(verticalAlignment = Alignment.CenterVertically) {
                                    Text(
                                        sub.name, fontSize = 13.sp, fontWeight = FontWeight.SemiBold,
                                        color = BirdsColors.ink(dark),
                                    )
                                    sub.authority?.let {
                                        Text(
                                            it, fontSize = 11.sp, color = BirdsColors.inkSub(dark),
                                            modifier = Modifier.padding(start = 6.dp),
                                        )
                                    }
                                }
                                sub.rangeText?.let {
                                    Text(it, fontSize = 11.5.sp, color = BirdsColors.inkSub(dark), lineHeight = 16.sp)
                                }
                            }
                        }
                        if (d.subspecies.size > 8 && !showAllSub) {
                            Text(
                                stringResource(R.string.show_all_subspecies, d.subspecies.size),
                                fontSize = 12.5.sp, color = BirdsColors.mossDeep(dark),
                                modifier = Modifier.clickable { showAllSub = true },
                            )
                        }
                    }
                }
            }
        }

        if (locked) {
            // Recordings are full-version content: while locked the
            // whole section collapses into the same lock card — no
            // rows, no play entry points, nothing handed to the
            // player or preloaded by it.
            item {
                MediaLockedCard(
                    onUnlock = { showPaywall = true },
                    modifier = Modifier.padding(top = 12.dp),
                )
            }
        } else {
            item {
                Row(
                    modifier = Modifier.padding(top = 12.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    SectionTitle(stringResource(R.string.recordings), Modifier.weight(1f))
                    Text(
                        pluralStringResource(R.plurals.recordings_count, sp.displayCallCount, sp.displayCallCount),
                        fontSize = 12.sp, color = BirdsColors.inkSub(dark),
                    )
                }
            }

            val fullList = allCalls ?: picks
            val shown = fullList.take(displayCount)
            items(shown, key = { it.id }) { call ->
                CallRow(
                    call, player, sp.displayName,
                    onPlay = { player.playCall(it, sp.displayName) },
                    onOpenPlayer = {
                        leavingForPlayer = true
                        onOpenPlayer(it, sp)
                    },
                )
            }

            val hasMoreToShow = displayCount < fullList.size ||
                (allCalls == null && sp.xcCount > picks.size)
            if (hasMoreToShow) {
                item {
                    GlassCard(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clickable(enabled = !loadingAll) {
                                if (allCalls == null) {
                                    scope.launch { loadAllCalls() }
                                } else {
                                    displayCount += 50
                                }
                            },
                        radius = 22,
                    ) {
                        Box(
                            modifier = Modifier
                                .fillMaxWidth()
                                .height(44.dp),
                            contentAlignment = Alignment.Center,
                        ) {
                            Text(
                                if (loadingAll) "…" else stringResource(R.string.load_more),
                                fontSize = 14.sp, fontWeight = FontWeight.SemiBold,
                                color = BirdsColors.mossDeep(dark),
                            )
                        }
                    }
                }
            }
        }

        // License card (iOS detail page has a dedicated one).
        item {
            SectionTitle(stringResource(R.string.license_title), Modifier.padding(top = 12.dp))
        }
        item {
            GlassCard(Modifier.fillMaxWidth(), radius = 20) {
                Column(
                    Modifier
                        .fillMaxWidth()
                        .padding(14.dp),
                    verticalArrangement = Arrangement.spacedBy(5.dp),
                ) {
                    Text(
                        stringResource(R.string.license_calls),
                        fontSize = 12.sp, color = BirdsColors.inkSub(dark), lineHeight = 17.sp,
                    )
                }
            }
        }
    }
    viewerIndex?.let { start ->
        PhotoViewerDialog(
            photos = galleryPhotos,
            stickerUrl = detail?.summary?.stickerUrl,
            startIndex = start,
            onClose = { viewerIndex = null },
        )
    }
    if (showPaywall) {
        PaywallDialog(app = app, onDismiss = { showPaywall = false })
    }
}

/** 40dp glass circle button (detail top bar). */
@Composable
fun GlassCircleButton(onClick: () -> Unit, content: @Composable () -> Unit) {
    val dark = isSystemInDarkTheme()
    Box(
        modifier = Modifier
            .size(40.dp)
            .background(BirdsColors.glassFill(dark), CircleShape)
            .border(1.5.dp, BirdsColors.glassBorder(dark), CircleShape)
            .clip(CircleShape)
            .clickable(onClick = onClick),
        contentAlignment = Alignment.Center,
    ) { content() }
}

/** One morphometrics cell (value over label), mirroring the trait row. */
@Composable
private fun MorphCell(value: String, label: String, dark: Boolean, modifier: Modifier = Modifier) {
    Column(
        modifier = modifier.padding(horizontal = 6.dp, vertical = 11.dp),
    ) {
        Text(
            value,
            fontSize = 14.sp, fontWeight = FontWeight.Bold,
            color = BirdsColors.ink(dark),
            maxLines = 1, overflow = TextOverflow.Ellipsis,
        )
        Text(
            label,
            fontSize = 10.5.sp, color = BirdsColors.inkSub(dark),
            modifier = Modifier.padding(top = 2.dp),
        )
    }
}

private fun formatMass(massG: Double?): String = when {
    massG == null -> "—"
    massG >= 1000 -> "%.1f kg".format(massG / 1000)
    else -> "%.0f g".format(massG)
}

/** AVONET habitat -> localized label (subset; full table with i18n M3). */
private fun habitatLabel(raw: String?): String {
    if (raw.isNullOrBlank()) return "—"
    if (!AppLanguage.isChinese) return raw
    return when (raw) {
        "Forest" -> "森林"
        "Woodland" -> "林地"
        "Wetland" -> "湿地"
        "Grassland" -> "草原"
        "Shrubland" -> "灌丛"
        "Marine" -> "海洋"
        "Coastal" -> "海岸"
        "Riverine" -> "河流"
        "Rock" -> "岩石"
        "Human Modified" -> "人类活动区"
        "Desert" -> "荒漠"
        "Tundra" -> "苔原"
        else -> raw
    }
}

private fun migrationLabel(raw: String?): String {
    if (raw.isNullOrBlank()) return "—"
    val zh = AppLanguage.isChinese
    return when (raw.lowercase()) {
        "sedentary" -> if (zh) "留鸟" else "Resident"
        "migratory" -> if (zh) "迁徙" else "Migratory"
        "partial" -> if (zh) "部分迁徙" else "Partial migrant"
        else -> raw
    }
}

/** China protection class, rendered as a proper label (iOS protectionLabel). */
private fun protectionLabel(cp: String): String {
    val zh = AppLanguage.isChinese
    return when (cp) {
        "Class I" -> if (zh) "国家一级保护" else "China Class I Protected"
        "Class II" -> if (zh) "国家二级保护" else "China Class II Protected"
        else -> cp
    }
}
