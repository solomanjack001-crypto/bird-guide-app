package com.solomanjack.birds.ui

import androidx.compose.foundation.background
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
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.ArrowBack
import androidx.compose.material3.Button
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil3.compose.AsyncImage
import com.solomanjack.birds.BirdsApp
import com.solomanjack.birds.R
import com.solomanjack.birds.data.AppLanguage
import com.solomanjack.birds.data.BirdCall
import com.solomanjack.birds.data.BirdsApi
import com.solomanjack.birds.data.SpeciesDetail
import com.solomanjack.birds.theme.BirdsColors
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

@Composable
fun SpeciesDetailScreen(app: BirdsApp, speciesId: String, onBack: () -> Unit) {
    val repo = remember { app.repository() }
    val player = app.audioPlayer

    val scope = rememberCoroutineScope()
    var detail by remember { mutableStateOf<SpeciesDetail?>(null) }
    var picks by remember { mutableStateOf<List<BirdCall>>(emptyList()) }
    var allCalls by remember { mutableStateOf<List<BirdCall>?>(null) }
    var loadingAll by remember { mutableStateOf(false) }

    LaunchedEffect(speciesId) {
        withContext(Dispatchers.IO) {
            detail = repo.detail(speciesId)
            picks = repo.calls(speciesId)
        }
    }

    val d = detail
    LazyColumn(
        modifier = Modifier.fillMaxSize(),
        contentPadding = PaddingValues(20.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        item {
            Row {
                IconButton(
                    onClick = onBack,
                    modifier = Modifier
                        .size(38.dp)
                        .clip(CircleShape)
                        .background(Color(0xFFF4F8F5)),
                ) {
                    Icon(Icons.Filled.ArrowBack, contentDescription = null, tint = BirdsColors.Ink)
                }
            }
        }

        if (d == null) {
            item { Text("…", color = BirdsColors.Sub) }
            return@LazyColumn
        }

        val sp = d.summary
        item {
            GlassCard(corner = 26) {
                Column(Modifier.padding(bottom = 16.dp)) {
                    AsyncImage(
                        model = sp.stickerUrl,
                        contentDescription = null,
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(225.dp)
                            .background(Color(0xFFF4F8F5)),
                        contentScale = ContentScale.Fit,
                    )
                    Column(
                        Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 18.dp),
                        horizontalAlignment = androidx.compose.ui.Alignment.CenterHorizontally,
                    ) {
                        Text(sp.displayName, fontSize = 24.sp, fontWeight = FontWeight.ExtraBold, color = BirdsColors.Ink)
                        Text(sp.scientificName, fontSize = 15.sp, fontStyle = FontStyle.Italic, color = BirdsColors.Sub)
                        Spacer(Modifier.height(6.dp))
                        Text(
                            "${sp.orderDisplay} · ${sp.familyDisplay}",
                            fontSize = 12.5.sp, color = BirdsColors.PrimaryDeep, fontWeight = FontWeight.SemiBold,
                        )
                        Spacer(Modifier.height(4.dp))
                        Text(stringResource(R.string.sticker_credit), fontSize = 10.5.sp, color = BirdsColors.Sub)
                    }
                }
            }
        }

        // AVONET 4-grid, same as iOS.
        item {
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    TraitCard(Modifier.weight(1f), formatMass(d.massG), stringResource(R.string.weight))
                    TraitCard(Modifier.weight(1f), d.wingMm?.let { "${it.toInt()} mm" } ?: "—", stringResource(R.string.wing_length))
                }
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    TraitCard(Modifier.weight(1f), d.habitat ?: "—", stringResource(R.string.habitat))
                    TraitCard(Modifier.weight(1f), migrationLabel(d.migration), stringResource(R.string.migration))
                }
            }
        }

        d.rangeDisplay?.takeIf { it.isNotBlank() }?.let { range ->
            item {
                GlassCard {
                    Column(Modifier.padding(16.dp)) {
                        Text(stringResource(R.string.range_title), fontSize = 16.sp, fontWeight = FontWeight.ExtraBold, color = BirdsColors.Ink)
                        Spacer(Modifier.height(6.dp))
                        Text(range, fontSize = 13.5.sp, color = BirdsColors.Sub, lineHeight = 20.sp)
                    }
                }
            }
        }

        item {
            Row {
                Text(
                    stringResource(R.string.recordings),
                    fontSize = 18.sp, fontWeight = FontWeight.ExtraBold, color = BirdsColors.Ink,
                    modifier = Modifier.weight(1f),
                )
                Text(
                    stringResource(R.string.recordings_count, sp.xcCount),
                    fontSize = 12.5.sp, color = BirdsColors.Sub,
                )
            }
        }

        val shown = allCalls ?: picks
        items(shown, key = { it.id }) { call ->
            CallRow(call, player, sp.displayName) { player.playCall(it, sp.displayName) }
        }

        if (allCalls == null && sp.xcCount > picks.size) {
            item {
                Button(
                    onClick = {
                        loadingAll = true
                        // fire and forget; state updates when loaded
                        scope.launch {
                            val merged = withContext(Dispatchers.IO) {
                                val remote = try { BirdsApi.remoteCalls(speciesId) } catch (e: Exception) { emptyList() }
                                val packXc = picks.mapNotNull { it.pageUrl?.trimEnd('/')?.substringAfterLast('/') }.toSet()
                                val extra = remote.filter { rc ->
                                    val xc = rc.pageUrl?.trimEnd('/')?.substringAfterLast('/')
                                    xc == null || xc !in packXc
                                }
                                (picks + extra).take(200)
                            }
                            allCalls = merged
                            loadingAll = false
                        }
                    },
                    enabled = !loadingAll,
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Text(if (loadingAll) "…" else stringResource(R.string.all_recordings))
                }
            }
        }
    }
}

@Composable
private fun TraitCard(modifier: Modifier, value: String, label: String) {
    GlassCard(modifier = modifier, corner = 16) {
        Column(Modifier.padding(horizontal = 14.dp, vertical = 12.dp)) {
            Text(value, fontSize = 16.5.sp, fontWeight = FontWeight.ExtraBold, color = BirdsColors.Ink, maxLines = 1)
            Text(label, fontSize = 12.sp, color = BirdsColors.Sub)
        }
    }
}

private fun formatMass(massG: Double?): String = when {
    massG == null -> "—"
    massG >= 1000 -> "%.1f kg".format(massG / 1000)
    massG >= 100 -> "${massG.toInt()} g"
    else -> "%.1f g".format(massG)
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
