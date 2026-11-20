package com.solomanjack.birds.ui

import android.text.format.DateFormat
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
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.KeyboardArrowDown
import androidx.compose.material.icons.filled.KeyboardArrowUp
import androidx.compose.material.icons.filled.Search
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.TextStyle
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

@Composable
fun GuideScreen(app: BirdsApp, onOpenSpecies: (String) -> Unit) {
    val repo = remember { app.repository() }
    val player = app.audioPlayer
    val scope = rememberCoroutineScope()
    val dark = isSystemInDarkTheme()

    val nowPlaying by player.nowPlaying.collectAsState()
    val isPlaying by player.isPlaying.collectAsState()

    var orders by remember { mutableStateOf<List<OrderInfo>>(emptyList()) }
    var selectedOrder by remember { mutableStateOf<OrderInfo?>(null) }
    var families by remember { mutableStateOf<List<FamilyInfo>>(emptyList()) }
    var expanded by remember { mutableStateOf<String?>(null) }
    val familySpecies = remember { mutableStateMapOf<String, List<SpeciesSummary>>() }

    var query by remember { mutableStateOf("") }
    var results by remember { mutableStateOf<List<SpeciesSummary>>(emptyList()) }

    LaunchedEffect(Unit) {
        withContext(Dispatchers.IO) {
            val list = repo.orders()
            orders = list
            selectedOrder = list.firstOrNull()
        }
    }
    LaunchedEffect(selectedOrder) {
        val order = selectedOrder ?: return@LaunchedEffect
        withContext(Dispatchers.IO) {
            families = repo.families(order.en)
            expanded = null
        }
    }
    LaunchedEffect(query) {
        if (query.isBlank()) {
            results = emptyList()
            return@LaunchedEffect
        }
        withContext(Dispatchers.IO) { results = repo.search(query.trim()) }
    }

    fun playBest(sp: SpeciesSummary) {
        if (nowPlaying?.speciesId == sp.id) {
            player.togglePlayPause()
            return
        }
        scope.launch {
            val call = withContext(Dispatchers.IO) { repo.bestCall(sp.id) }
            if (call != null) player.playCall(call, sp.displayName)
        }
    }

    val eyebrow = remember {
        val pattern = DateFormat.getBestDateTimePattern(Locale.getDefault(), "MMMMdEEEE")
        java.text.SimpleDateFormat(pattern, Locale.getDefault()).format(Calendar.getInstance().time)
    }

    Column(Modifier.fillMaxSize()) {
        // Header: eyebrow + title + glass search field (iOS GuideView).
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
                    .padding(top = 16.dp),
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
                }
            }
        }

        if (query.isNotBlank()) {
            LazyColumn(
                modifier = Modifier.fillMaxSize(),
                contentPadding = PaddingValues(start = 24.dp, end = 24.dp, top = 14.dp, bottom = 24.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                items(results, key = { it.id }) { sp ->
                    SpeciesListRow(
                        species = sp,
                        isPlayingThis = nowPlaying?.speciesId == sp.id && isPlaying,
                        onPlayBest = if (sp.hasCalls) ({ playBest(sp) }) else null,
                        onClick = { onOpenSpecies(sp.id) },
                    )
                }
            }
            return@Column
        }

        // Order pills.
        LazyRow(
            modifier = Modifier.padding(top = 14.dp),
            contentPadding = PaddingValues(horizontal = 24.dp),
            horizontalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            items(orders, key = { it.en }) { order ->
                PillChip(order.display, selectedOrder?.en == order.en) { selectedOrder = order }
            }
        }

        // Family cards; the expanded family unfolds into grid cards.
        LazyColumn(
            modifier = Modifier.fillMaxSize(),
            contentPadding = PaddingValues(start = 24.dp, end = 24.dp, top = 14.dp, bottom = 24.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            families.forEach { family ->
                item(key = "fam-${family.en}") {
                    GlassCard(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clickable {
                                val opening = expanded != family.en
                                expanded = if (opening) family.en else null
                                if (opening && familySpecies[family.en] == null) {
                                    scope.launch {
                                        val list = withContext(Dispatchers.IO) {
                                            repo.speciesByFamily(family.en)
                                        }
                                        familySpecies[family.en] = list
                                    }
                                }
                            },
                        radius = 16,
                    ) {
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(horizontal = 16.dp, vertical = 12.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Column(Modifier.weight(1f)) {
                                Text(
                                    family.display,
                                    fontSize = 16.sp, fontWeight = FontWeight.SemiBold,
                                    color = BirdsColors.ink(dark),
                                    maxLines = 1, overflow = TextOverflow.Ellipsis,
                                )
                                Text(
                                    "${family.en} · ${family.speciesCount}",
                                    fontSize = 12.sp, color = BirdsColors.inkSub(dark),
                                    maxLines = 1, overflow = TextOverflow.Ellipsis,
                                )
                            }
                            Icon(
                                if (expanded == family.en) Icons.Filled.KeyboardArrowUp
                                else Icons.Filled.KeyboardArrowDown,
                                contentDescription = null,
                                tint = BirdsColors.inkSub(dark),
                                modifier = Modifier.size(20.dp),
                            )
                        }
                    }
                }
                if (expanded == family.en) {
                    val list = familySpecies[family.en] ?: emptyList()
                    items(list.chunked(2), key = { "row-${family.en}-${it.first().id}" }) { pair ->
                        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                            pair.forEach { sp ->
                                SpeciesGridCard(sp, Modifier.weight(1f)) { onOpenSpecies(sp.id) }
                            }
                            if (pair.size == 1) Spacer(Modifier.weight(1f))
                        }
                    }
                }
            }
        }
    }
}
