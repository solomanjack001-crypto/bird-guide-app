package com.solomanjack.birds.ui

import androidx.compose.foundation.clickable
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Arrangement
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
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.ChevronRight
import androidx.compose.material.icons.filled.Lock
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.solomanjack.birds.BirdsApp
import com.solomanjack.birds.BuildConfig
import com.solomanjack.birds.R
import com.solomanjack.birds.data.BirdsApi
import com.solomanjack.birds.data.FavoritesStore
import com.solomanjack.birds.data.SpeciesSummary
import com.solomanjack.birds.theme.BirdsColors
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/** Profile tab (iOS MineView parity): real local stats, favorites,
 *  listening history, data-source attribution, feedback. */
@Composable
fun ProfileScreen(
    app: BirdsApp,
    onOpenSpecies: (String) -> Unit,
    onOpenLifeList: () -> Unit,
) {
    val dark = isSystemInDarkTheme()
    val context = LocalContext.current
    val favorites = remember { FavoritesStore(context) }
    val scope = rememberCoroutineScope()
    var favSpecies by remember { mutableStateOf<List<SpeciesSummary>>(emptyList()) }
    var historySpecies by remember { mutableStateOf<List<SpeciesSummary>>(emptyList()) }
    // Life list （见过清单， P1): summary card data + row badges.
    val lifeEntries by app.lifeList.entries.collectAsState()
    val lifeSeenIds = remember(lifeEntries) {
        lifeEntries.mapTo(HashSet()) { it.speciesId }
    }
    var lifeRecent by remember { mutableStateOf<List<SpeciesSummary>>(emptyList()) }
    // Paywall entry （付费墙第一期）: unlock row / unlocked status row.
    val unlocked by app.entitlements.unlocked.collectAsState()
    // DEBUG override state (toggle row below is DEBUG-gated).
    val debugUnlocked by app.entitlements.debugUnlocked.collectAsState()
    var showPaywall by remember { mutableStateOf(false) }
    var showFeedback by remember { mutableStateOf(false) }
    var feedbackText by remember { mutableStateOf("") }
    var feedbackState by remember { mutableStateOf(0) } // 0 idle, 1 sent, 2 failed

    LaunchedEffect(Unit) {
        withContext(Dispatchers.IO) {
            val repo = app.repository()
            favSpecies = favorites.ids().mapNotNull { repo.speciesById(it) }
                .sortedBy { it.displayName }
            historySpecies = app.history.recent().mapNotNull { repo.speciesById(it) }
        }
    }

    LaunchedEffect(lifeEntries) {
        lifeRecent = withContext(Dispatchers.IO) {
            val repo = app.repository()
            app.lifeList.recent(3).mapNotNull { repo.speciesById(it.speciesId) }
        }
    }

    LazyColumn(
        modifier = Modifier.fillMaxSize(),
        contentPadding = androidx.compose.foundation.layout.PaddingValues(
            start = 24.dp, end = 24.dp, bottom = 24.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        item {
            Text(
                stringResource(R.string.tab_profile),
                fontSize = 28.sp, fontWeight = FontWeight.ExtraBold,
                color = BirdsColors.ink(dark),
                modifier = Modifier.padding(top = 18.dp, bottom = 4.dp),
            )
        }
        item {
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                StatCard(Modifier.weight(1f), favSpecies.size.toString(),
                    stringResource(R.string.profile_stat_favorites), dark)
                StatCard(Modifier.weight(1f), app.history.listenedCount().toString(),
                    stringResource(R.string.profile_stat_listened), dark)
            }
        }
        item {
            // Life-list summary card (P1): total + this-year count
            // and the three most recent sightings' thumbnails
            // (sticker-first chain, like everywhere in the list);
            // tap opens the Life List screen.
            GlassCard(
                Modifier
                    .fillMaxWidth()
                    .clickable { onOpenLifeList() },
                radius = 20,
            ) {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(16.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Column(Modifier.weight(1f)) {
                        Text(
                            stringResource(R.string.lifelist_total, lifeEntries.size),
                            fontSize = 16.sp, fontWeight = FontWeight.Bold,
                            color = BirdsColors.ink(dark),
                        )
                        Text(
                            "${stringResource(R.string.lifelist_new_this_year)} · ${app.lifeList.thisYearCount}",
                            fontSize = 12.sp, color = BirdsColors.inkSub(dark),
                            modifier = Modifier.padding(top = 2.dp),
                        )
                    }
                    lifeRecent.forEach { sp ->
                        StickerView(sp.displayImageUrl, size = 40)
                        Spacer(Modifier.width(6.dp))
                    }
                    Icon(
                        Icons.Filled.ChevronRight, contentDescription = null,
                        tint = BirdsColors.inkSub(dark),
                        modifier = Modifier.size(18.dp),
                    )
                }
            }
        }
        item {
            GlassCard(
                Modifier
                    .fillMaxWidth()
                    .then(
                        if (unlocked) Modifier
                        else Modifier.clickable { showPaywall = true }
                    ),
                radius = 20,
            ) {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(16.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Icon(
                        Icons.Filled.Lock, contentDescription = null,
                        tint = BirdsColors.mossDeep(dark),
                        modifier = Modifier.size(20.dp),
                    )
                    Spacer(Modifier.width(10.dp))
                    Text(
                        stringResource(
                            if (unlocked) R.string.paywall_unlocked
                            else R.string.paywall_unlock
                        ),
                        fontSize = 15.sp, fontWeight = FontWeight.SemiBold,
                        color = BirdsColors.ink(dark),
                    )
                }
            }
        }
        if (BuildConfig.DEBUG) {
            item {
                // DEBUG-only entitlement override: preview the
                // full (paid) experience before the Play product
                // exists. Release builds never render this row.
                GlassCard(Modifier.fillMaxWidth(), radius = 20) {
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(16.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Text(
                            "调试解锁 · Unlock all (DEBUG)",
                            fontSize = 15.sp, fontWeight = FontWeight.SemiBold,
                            color = BirdsColors.ink(dark),
                            modifier = Modifier.weight(1f),
                        )
                        Switch(
                            checked = debugUnlocked,
                            onCheckedChange = {
                                app.entitlements.setDebugUnlocked(it)
                            },
                        )
                    }
                }
            }
        }
        item {
            SectionTitle(stringResource(R.string.profile_favorites), dark)
            if (favSpecies.isEmpty()) {
                EmptyHint(stringResource(R.string.profile_empty_favorites), dark)
            }
        }
        items(favSpecies, key = { "fav-${it.id}" }) { sp ->
            SpeciesListRow(
                sp, isPlayingThis = false, onPlayBest = null,
                seen = lifeSeenIds.contains(sp.id),
            ) { onOpenSpecies(sp.id) }
        }
        item {
            SectionTitle(stringResource(R.string.profile_history), dark)
            if (historySpecies.isEmpty()) {
                EmptyHint(stringResource(R.string.profile_empty_history), dark)
            }
        }
        items(historySpecies, key = { "his-${it.id}" }) { sp ->
            SpeciesListRow(
                sp, isPlayingThis = false, onPlayBest = null,
                seen = lifeSeenIds.contains(sp.id),
            ) { onOpenSpecies(sp.id) }
        }
        item {
            SectionTitle(stringResource(R.string.profile_about_title), dark)
            GlassCard(Modifier.fillMaxWidth(), radius = 20) {
                Text(
                    stringResource(R.string.profile_about_body),
                    fontSize = 12.sp, lineHeight = 18.sp,
                    color = BirdsColors.inkSub(dark),
                    modifier = Modifier.padding(16.dp),
                )
            }
        }
        item {
            Spacer(Modifier.height(4.dp))
            Button(
                onClick = { feedbackState = 0; showFeedback = true },
                colors = ButtonDefaults.buttonColors(
                    containerColor = BirdsColors.mossDeep(dark)),
                modifier = Modifier.fillMaxWidth(),
            ) { Text(stringResource(R.string.profile_feedback)) }
            if (feedbackState == 1) {
                Text(stringResource(R.string.profile_sent), fontSize = 12.sp,
                    color = BirdsColors.mossDeep(dark),
                    modifier = Modifier.padding(top = 8.dp))
            } else if (feedbackState == 2) {
                Text(stringResource(R.string.profile_send_failed), fontSize = 12.sp,
                    color = BirdsColors.Danger,
                    modifier = Modifier.padding(top = 8.dp))
            }
        }
    }

    if (showPaywall) {
        PaywallDialog(app = app, onDismiss = { showPaywall = false })
    }

    if (showFeedback) {
        AlertDialog(
            onDismissRequest = { showFeedback = false },
            title = { Text(stringResource(R.string.profile_feedback)) },
            text = {
                OutlinedTextField(
                    value = feedbackText,
                    onValueChange = { feedbackText = it },
                    placeholder = { Text(stringResource(R.string.profile_feedback_hint)) },
                    minLines = 3,
                )
            },
            confirmButton = {
                TextButton(
                    enabled = feedbackText.isNotBlank(),
                    onClick = {
                        val msg = feedbackText
                        showFeedback = false
                        feedbackText = ""
                        scope.launch {
                            feedbackState =
                                if (BirdsApi.feedback("suggestion", msg)) 1 else 2
                        }
                    },
                ) { Text(stringResource(R.string.profile_send)) }
            },
            dismissButton = {
                TextButton(onClick = { showFeedback = false }) {
                    Text(stringResource(R.string.cancel))
                }
            },
        )
    }
}

@Composable
private fun StatCard(modifier: Modifier, value: String, label: String, dark: Boolean) {
    GlassCard(modifier, radius = 20) {
        Column(Modifier.padding(16.dp)) {
            Text(value, fontSize = 24.sp, fontWeight = FontWeight.ExtraBold,
                color = BirdsColors.ink(dark))
            Text(label, fontSize = 12.sp, color = BirdsColors.inkSub(dark),
                modifier = Modifier.padding(top = 2.dp))
        }
    }
}

@Composable
private fun SectionTitle(text: String, dark: Boolean) {
    Text(
        text, fontSize = 18.sp, fontWeight = FontWeight.ExtraBold,
        color = BirdsColors.ink(dark),
        modifier = Modifier.padding(top = 10.dp, bottom = 2.dp),
    )
}

@Composable
private fun EmptyHint(text: String, dark: Boolean) {
    Text(text, fontSize = 13.sp, color = BirdsColors.inkSub(dark),
        modifier = Modifier.padding(vertical = 4.dp))
}
