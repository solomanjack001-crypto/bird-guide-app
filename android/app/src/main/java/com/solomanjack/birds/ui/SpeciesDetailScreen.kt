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
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.ArrowBack
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.ChevronRight
import androidx.compose.material.icons.filled.Favorite
import androidx.compose.material.icons.filled.FavoriteBorder
import androidx.compose.material.icons.outlined.CheckCircle
import androidx.compose.material3.Icon
import androidx.compose.material3.SnackbarDuration
import androidx.compose.material3.SnackbarHost
import androidx.compose.material3.SnackbarHostState
import androidx.compose.material3.SnackbarResult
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
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import android.content.Intent
import android.net.Uri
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
fun SpeciesDetailScreen(
    app: BirdsApp,
    speciesId: String,
    onBack: () -> Unit,
    onOpenPlayer: (BirdCall, SpeciesSummary) -> Unit,
    onOpenSpecies: (String) -> Unit,
) {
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
    // Similar species （相似物种， P1): same-genus summaries for the
    // card strip after the ID notes.
    var congeners by remember { mutableStateOf<List<SpeciesSummary>>(emptyList()) }
    // Life list （见过清单， P1): the seen entry for THIS species,
    // observed from the store so the capsule and the edit dialog
    // stay in sync with every other surface.
    val lifeEntries by app.lifeList.entries.collectAsState()
    val seenEntry = lifeEntries.firstOrNull { it.speciesId == speciesId }
    var showLifeEdit by remember { mutableStateOf(false) }
    val snackbarHostState = remember { SnackbarHostState() }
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
            congeners = det?.genus?.let { repo.congeners(it, speciesId) }
                ?: emptyList()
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
    // P1 labels, hoisted for the same reason (used inside section
    // builders below, some of which sit at LazyColumn scope level).
    val similarTitle = stringResource(R.string.similar_title)
    val conservationTitle = stringResource(R.string.conservation_title)
    val citesAppendixLabel = stringResource(R.string.cites_appendix)
    val chinaClass1Label = stringResource(R.string.china_class1)
    val chinaClass2Label = stringResource(R.string.china_class2)
    val externalTitle = stringResource(R.string.external_title)
    val wikipediaLabel = stringResource(R.string.external_wikipedia)
    val seenMarkLabel = stringResource(R.string.seen_mark)
    val seenMarkedLabel = stringResource(R.string.seen_marked)
    val lifelistAddedLabel = stringResource(R.string.lifelist_added)
    val lifelistUndoLabel = stringResource(R.string.lifelist_undo)

    /** China protection class as a proper label (catalog strings;
     *  the stored values are "Class I" / "Class II"). */
    fun protectionText(cp: String): String = when (cp) {
        "Class I" -> chinaClass1Label
        "Class II" -> chinaClass2Label
        else -> cp
    }

    /** Zero-friction mark （见过）: record today, confirm with a
     *  snackbar carrying 撤销 — no form, no interruption. Marking
     *  is the user's own data: it works for every species, locked
     *  or not. */
    fun markSeen() {
        app.lifeList.mark(speciesId)
        scope.launch {
            val result = snackbarHostState.showSnackbar(
                message = lifelistAddedLabel,
                actionLabel = lifelistUndoLabel,
                duration = SnackbarDuration.Short,
            )
            if (result == SnackbarResult.ActionPerformed) {
                app.lifeList.remove(speciesId)
            }
        }
    }

    Box(Modifier.fillMaxSize()) {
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
                // 见过 capsule beside the heart (iOS seenButton):
                // unmarked = one tap marks today; marked = 已见过 +
                // the day, tap opens the edit dialog.
                val entry = seenEntry
                // Spring pop on mark/unmark (graphicsLayer only,
                // no layout change).
                val seenPop = rememberSpringPopScale(entry != null, peak = 1.12f)
                Box(
                    modifier = Modifier
                        .height(40.dp)
                        .graphicsLayer {
                            scaleX = seenPop
                            scaleY = seenPop
                        }
                        .background(BirdsColors.glassFill(dark), RoundedCornerShape(50))
                        .border(1.5.dp, BirdsColors.glassBorder(dark), RoundedCornerShape(50))
                        .clip(RoundedCornerShape(50))
                        .clickable {
                            if (entry != null) showLifeEdit = true else markSeen()
                        }
                        .padding(horizontal = 13.dp),
                    contentAlignment = Alignment.Center,
                ) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(
                            if (entry != null) Icons.Filled.CheckCircle
                            else Icons.Outlined.CheckCircle,
                            contentDescription = null,
                            tint = if (entry != null) BirdsColors.mossDeep(dark)
                            else BirdsColors.ink(dark),
                            modifier = Modifier.size(15.dp),
                        )
                        Spacer(Modifier.width(5.dp))
                        if (entry != null) {
                            Text(
                                seenMarkedLabel,
                                fontSize = 12.sp, fontWeight = FontWeight.Bold,
                                color = BirdsColors.mossDeep(dark),
                            )
                            Spacer(Modifier.width(4.dp))
                            Text(
                                // "yyyy-MM-dd" -> "MM-dd" (iOS shows
                                // month/day on the capsule).
                                entry.seenDay.drop(5),
                                fontSize = 11.sp, color = BirdsColors.inkSub(dark),
                            )
                        } else {
                            Text(
                                seenMarkLabel,
                                fontSize = 12.sp, fontWeight = FontWeight.Bold,
                                color = BirdsColors.ink(dark),
                            )
                        }
                    }
                }
                Spacer(Modifier.width(10.dp))
                // Heart spring-pops on every favorite toggle.
                val favPop = rememberSpringPopScale(isFav, peak = 1.35f)
                GlassCircleButton(onClick = { isFav = favorites.toggle(speciesId) }) {
                    Icon(
                        if (isFav) Icons.Filled.Favorite else Icons.Filled.FavoriteBorder,
                        contentDescription = null,
                        tint = if (isFav) BirdsColors.Heart else BirdsColors.inkSub(dark),
                        modifier = Modifier.size(20.dp).graphicsLayer {
                            scaleX = favPop
                            scaleY = favPop
                        },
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
                                TintPill(protectionText(it), BirdsColors.mossDeep(dark))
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

        // Similar species （相似物种， P1): same-genus species as a
        // horizontal card strip, right after the ID notes — the
        // notes say what THIS bird looks like, this strip answers
        // "what might it be confused with". Cards run the standard
        // single-image chain (own sticker → first photo →
        // silhouette; locked species get that same preview chain).
        // No difference text — the pack has no structured
        // comparison data, and inventing distinctions is worse
        // than none. The whole section hides when the genus has
        // no other species.
        if (congeners.isNotEmpty()) {
            item {
                SectionTitle(similarTitle, Modifier.padding(top = 12.dp))
            }
            item {
                LazyRow(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    items(congeners, key = { it.id }) { kin ->
                        Column(
                            modifier = Modifier
                                .width(96.dp)
                                .clickable { onOpenSpecies(kin.id) }
                                .padding(vertical = 2.dp),
                            horizontalAlignment = Alignment.CenterHorizontally,
                        ) {
                            StickerView(kin.displayImageUrl, size = 76)
                            Text(
                                kin.displayName,
                                fontSize = 12.sp, fontWeight = FontWeight.Bold,
                                color = BirdsColors.ink(dark),
                                maxLines = 1, overflow = TextOverflow.Ellipsis,
                                modifier = Modifier.padding(top = 6.dp),
                            )
                            Text(
                                kin.scientificName,
                                fontSize = 10.sp, fontStyle = FontStyle.Italic,
                                color = BirdsColors.inkSub(dark),
                                maxLines = 1, overflow = TextOverflow.Ellipsis,
                                modifier = Modifier.padding(top = 1.dp),
                            )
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
        // Conservation chips for the eco card's 保护现状 row (P1):
        // IUCN as stored, China's protection class, CITES appendix
        // — only the values the pack actually has; empty when it
        // has none of the three.
        val conservationChips = listOfNotNull(
            d.iucn?.takeIf { it.isNotBlank() }?.let {
                iucnLabelText(it) to BirdsColors.iucn(it)
            },
            d.chinaProtection?.takeIf { it.isNotBlank() }?.let {
                protectionText(it) to BirdsColors.mossDeep(dark)
            },
            d.cites?.takeIf { it.isNotBlank() }?.let {
                "$citesAppendixLabel $it" to BirdsColors.mossDeep(dark)
            },
        )
        if (d.ecoIntro != null || ecoRows.isNotEmpty() || conservationChips.isNotEmpty()) {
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
                        if (conservationChips.isNotEmpty()) {
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                Text(
                                    conservationTitle,
                                    fontSize = 12.5.sp, color = BirdsColors.inkSub(dark),
                                    modifier = Modifier.width(64.dp),
                                )
                                Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                    conservationChips.forEach { (text, color) ->
                                        TintPill(text, color)
                                    }
                                }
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

        // External links （外部资料， P1): outbound reference links
        // built from the species row's external ids, in a fixed
        // order — Wikipedia （中文）, eBird, Avibase, GBIF,
        // Wikidata — one row per id the pack actually has. All
        // open in the system browser; nothing is embedded.
        val externalLinks: List<Pair<String, String>> = mutableListOf<Pair<String, String>>().apply {
            d.wikipediaZh?.takeIf { it.isNotBlank() }?.let { add(wikipediaLabel to it) }
            d.ebirdCode?.takeIf { it.isNotBlank() }?.let {
                add("eBird" to "https://ebird.org/species/$it")
            }
            d.avibaseId?.takeIf { it.isNotBlank() }?.let { raw ->
                val id = raw.removePrefix("avibase-")
                add("Avibase" to "https://avibase.bsc-eoc.org/species.jsp?avibaseid=$id")
            }
            d.gbifId?.takeIf { it.isNotBlank() }?.let {
                add("GBIF" to "https://www.gbif.org/species/$it")
            }
            d.wikidataId?.takeIf { it.isNotBlank() }?.let {
                add("Wikidata" to "https://www.wikidata.org/wiki/$it")
            }
        }
        if (externalLinks.isNotEmpty()) {
            item {
                SectionTitle(externalTitle, Modifier.padding(top = 12.dp))
            }
            item {
                GlassCard(Modifier.fillMaxWidth(), radius = 20) {
                    Column(Modifier.fillMaxWidth()) {
                        externalLinks.forEachIndexed { idx, (name, url) ->
                            if (idx > 0) {
                                Box(
                                    Modifier
                                        .fillMaxWidth()
                                        .height(1.dp)
                                        .padding(start = 16.dp)
                                        .background(BirdsColors.hairline(dark))
                                )
                            }
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clickable {
                                        try {
                                            context.startActivity(
                                                Intent(Intent.ACTION_VIEW, Uri.parse(url))
                                            )
                                        } catch (e: Exception) {
                                            // No browser installed: the
                                            // row simply does nothing.
                                        }
                                    }
                                    .padding(horizontal = 16.dp, vertical = 13.dp),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Text(
                                    name,
                                    fontSize = 14.sp, fontWeight = FontWeight.SemiBold,
                                    color = BirdsColors.ink(dark),
                                )
                                Spacer(Modifier.weight(1f))
                                Icon(
                                    Icons.Filled.ChevronRight, contentDescription = null,
                                    tint = BirdsColors.inkSub(dark).copy(alpha = 0.6f),
                                    modifier = Modifier.size(15.dp),
                                )
                            }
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
        SnackbarHost(
            hostState = snackbarHostState,
            modifier = Modifier
                .align(Alignment.BottomCenter)
                .padding(16.dp),
        )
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
    if (showLifeEdit) {
        seenEntry?.let { entry ->
            LifeListEditDialog(
                entry = entry,
                speciesName = detail?.summary?.displayName ?: speciesId,
                onDismiss = { showLifeEdit = false },
                onSave = { day, location, note ->
                    app.lifeList.update(entry, day, location, note)
                    showLifeEdit = false
                },
                onRemove = {
                    app.lifeList.remove(speciesId)
                    showLifeEdit = false
                },
            )
        }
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


