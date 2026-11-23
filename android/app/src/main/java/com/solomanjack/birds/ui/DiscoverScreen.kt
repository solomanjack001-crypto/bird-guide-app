package com.solomanjack.birds.ui

import android.text.format.DateFormat
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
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
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Pause
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material.icons.filled.Search
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.solomanjack.birds.BirdsApp
import com.solomanjack.birds.R
import com.solomanjack.birds.data.BirdCall
import com.solomanjack.birds.data.BirdsApi
import com.solomanjack.birds.data.SpeciesSummary
import com.solomanjack.birds.theme.BirdsColors
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.util.Calendar
import java.util.Locale

/** Habitat buckets with their AVONET habitat values (iOS HabitatBucket). */
private data class HabitatBucket(val labelRes: Int, val avonet: List<String>)

private val HabitatBuckets = listOf(
    HabitatBucket(R.string.habitat_waterside, listOf("Riverine", "Coastal")),
    HabitatBucket(R.string.habitat_forest, listOf("Forest", "Woodland", "Shrubland")),
    HabitatBucket(R.string.habitat_urban, listOf("Human Modified")),
    HabitatBucket(R.string.habitat_mountain, listOf("Rock")),
    HabitatBucket(R.string.habitat_wetland, listOf("Wetland", "Marine")),
)

@Composable
fun DiscoverScreen(app: BirdsApp, onOpenSpecies: (String) -> Unit, onGoGuide: () -> Unit) {
    // Page-scoped playback （泉 2026-11-20): leaving Discover
    // (tab switch or opening a species) pauses what it started.
    DisposableEffect(Unit) {
        onDispose { app.audioPlayer.pause() }
    }
    val repo = remember { app.repository() }
    val dark = isSystemInDarkTheme()
    var daily by remember { mutableStateOf<SpeciesSummary?>(null) }
    var dailyCall by remember { mutableStateOf<BirdCall?>(null) }
    var hot by remember { mutableStateOf<List<SpeciesSummary>>(emptyList()) }
    var bucket by remember { mutableStateOf(HabitatBuckets[1]) } // 林间， as on iOS
    var habitatSpecies by remember { mutableStateOf<List<SpeciesSummary>>(emptyList()) }

    LaunchedEffect(Unit) {
        withContext(Dispatchers.IO) {
            val hotList = repo.popular(12)
            hot = hotList
            val id = BirdsApi.dailyBirdSpeciesId()
            val sp = id?.let { repo.speciesById(it) } ?: run {
                // Offline fallback: rotate the hot pool by day of year (iOS).
                val day = Calendar.getInstance().get(Calendar.DAY_OF_YEAR)
                if (hotList.isEmpty()) null else hotList[day % hotList.size]
            }
            daily = sp
            if (sp != null) dailyCall = repo.bestCall(sp.id)
        }
    }
    LaunchedEffect(bucket) {
        withContext(Dispatchers.IO) {
            habitatSpecies = repo.speciesByHabitats(bucket.avonet, 6)
        }
    }

    val hour = Calendar.getInstance().get(Calendar.HOUR_OF_DAY)
    val greeting = stringResource(
        when (hour) {
            in 5..10 -> R.string.greet_morning
            in 11..13 -> R.string.greet_noon
            in 14..18 -> R.string.greet_afternoon
            else -> R.string.greet_evening
        }
    )
    val eyebrow = remember {
        val pattern = DateFormat.getBestDateTimePattern(Locale.getDefault(), "MMMMdEEEE")
        java.text.SimpleDateFormat(pattern, Locale.getDefault()).format(Calendar.getInstance().time)
    }

    LazyColumn(
        modifier = Modifier.fillMaxSize(),
        contentPadding = PaddingValues(start = 24.dp, end = 24.dp, bottom = 24.dp),
    ) {
        // Header (iOS: eyebrow 12 tracked moss, greeting 28 bold, search pill)
        item {
            Column {
                Text(
                    eyebrow,
                    fontSize = 12.sp, fontWeight = FontWeight.SemiBold,
                    letterSpacing = 1.sp, color = BirdsColors.moss(dark),
                    modifier = Modifier.padding(top = 14.dp),
                )
                Text(
                    greeting,
                    fontSize = 28.sp, fontWeight = FontWeight.Bold,
                    color = BirdsColors.ink(dark),
                    modifier = Modifier.padding(top = 3.dp),
                )
                GlassCard(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 16.dp)
                        .clickable(onClick = onGoGuide),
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
                        Text(
                            stringResource(R.string.search_pill),
                            fontSize = 14.sp, color = BirdsColors.inkSub(dark),
                        )
                    }
                }
            }
        }

        daily?.let { bird ->
            item {
                TodayCard(bird, dailyCall, app, Modifier.padding(top = 16.dp)) {
                    onOpenSpecies(bird.id)
                }
            }
        }

        if (hot.isNotEmpty()) {
            item {
                SectionTitle(stringResource(R.string.popular_sounds), Modifier.padding(top = 22.dp))
            }
            item {
                LazyRow(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 10.dp),
                    horizontalArrangement = Arrangement.spacedBy(12.dp),
                ) {
                    items(hot) { sp -> HotCard(sp) { onOpenSpecies(sp.id) } }
                }
            }
        }

        item {
            SectionTitle(stringResource(R.string.explore_by_habitat), Modifier.padding(top = 22.dp))
        }
        item {
            LazyRow(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 14.dp),
                horizontalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                items(HabitatBuckets) { b ->
                    PillChip(stringResource(b.labelRes), bucket == b) { bucket = b }
                }
            }
        }
        item {
            Column(
                modifier = Modifier.padding(top = 12.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                habitatSpecies.chunked(2).forEach { pair ->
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

@Composable
private fun TodayCard(
    bird: SpeciesSummary,
    call: BirdCall?,
    app: BirdsApp,
    modifier: Modifier = Modifier,
    onClick: () -> Unit,
) {
    val player = app.audioPlayer
    val nowPlaying by player.nowPlaying.collectAsState()
    val isPlaying by player.isPlaying.collectAsState()
    val isDailyPlaying = nowPlaying?.speciesId == bird.id && isPlaying
    val shape = RoundedCornerShape(24.dp)

    Box(
        modifier = modifier
            .fillMaxWidth()
            .shadow(
                elevation = 14.dp, shape = shape,
                ambientColor = Color(0x520FA898), spotColor = Color(0x520FA898),
            )
            .background(BirdsColors.todayBrush, shape)
            .clip(shape)
            .clickable(onClick = onClick),
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(20.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            CutoutImage(bird.displayImageUrl, height = 70, modifier = Modifier.width(70.dp))
            Spacer(Modifier.width(14.dp))
            Column(Modifier.weight(1f)) {
                Text(
                    stringResource(R.string.sound_of_the_day),
                    fontSize = 11.sp, fontWeight = FontWeight.SemiBold,
                    letterSpacing = 1.sp, color = Color.White.copy(alpha = 0.85f),
                )
                Text(
                    bird.displayName,
                    fontSize = 19.sp, fontWeight = FontWeight.Bold, color = Color.White,
                    maxLines = 1, overflow = TextOverflow.Ellipsis,
                    modifier = Modifier.padding(top = 2.dp),
                )
                Text(
                    bird.scientificName,
                    fontSize = 11.5.sp, fontStyle = FontStyle.Italic,
                    color = Color.White.copy(alpha = 0.8f),
                    maxLines = 1, overflow = TextOverflow.Ellipsis,
                    modifier = Modifier.padding(top = 1.dp),
                )
            }
            EQBars(playing = isDailyPlaying)
            Spacer(Modifier.width(12.dp))
            val playable = call?.takeIf { it.playUrl != null }
            Box(
                modifier = Modifier
                    .size(46.dp)
                    .shadow(8.dp, CircleShape, ambientColor = Color(0x26000000), spotColor = Color(0x26000000))
                    .background(Color.White, CircleShape)
                    .clip(CircleShape)
                    .clickable(enabled = playable != null) {
                        if (playable != null) player.playCall(playable, bird.displayName)
                    },
                contentAlignment = Alignment.Center,
            ) {
                Icon(
                    if (isDailyPlaying) Icons.Filled.Pause else Icons.Filled.PlayArrow,
                    contentDescription = null,
                    tint = BirdsColors.MossDeep,
                    modifier = Modifier.size(22.dp),
                )
            }
        }
    }
}

/** Animated equalizer bars (iOS EQBars): 4 white bars on the today card. */
@Composable
private fun EQBars(playing: Boolean) {
    val transition = rememberInfiniteTransition(label = "eq")
    Row(
        verticalAlignment = Alignment.Bottom,
        horizontalArrangement = Arrangement.spacedBy(3.dp),
        modifier = Modifier.height(18.dp),
    ) {
        for (i in 0 until 4) {
            val fraction by transition.animateFloat(
                initialValue = 0.35f,
                targetValue = if (playing) 1f else 0.35f,
                animationSpec = infiniteRepeatable(
                    animation = tween(durationMillis = 420 + i * 130),
                    repeatMode = RepeatMode.Reverse,
                ),
                label = "eq$i",
            )
            Box(
                modifier = Modifier
                    .width(4.dp)
                    .height((18 * (if (playing) fraction else 0.35f)).dp)
                    .background(Color.White.copy(alpha = 0.9f), RoundedCornerShape(2.dp)),
            )
        }
    }
}

/** Hot rail card: 108 wide, cutout + name + count pill (iOS hotRow). */
@Composable
private fun HotCard(species: SpeciesSummary, onClick: () -> Unit) {
    val dark = isSystemInDarkTheme()
    GlassCard(
        modifier = Modifier
            .width(108.dp)
            .height(138.dp)
            .clickable(onClick = onClick),
        radius = 20,
    ) {
        Column(
            modifier = Modifier.fillMaxSize(),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            CutoutImage(species.displayImageUrl, height = 62, modifier = Modifier.padding(top = 14.dp))
            Text(
                species.displayName,
                fontSize = 13.sp, fontWeight = FontWeight.Bold,
                color = BirdsColors.ink(dark),
                maxLines = 1, overflow = TextOverflow.Ellipsis,
                modifier = Modifier.padding(top = 6.dp, start = 6.dp, end = 6.dp),
            )
            Text(
                if (species.displayCallCount > 0) {
                    pluralStringResource(R.plurals.recordings_count, species.displayCallCount, species.displayCallCount)
                } else {
                    stringResource(R.string.no_recordings)
                },
                fontSize = 10.sp, fontWeight = FontWeight.Bold,
                color = BirdsColors.mossDeep(dark),
                modifier = Modifier
                    .padding(top = 6.dp)
                    .background(BirdsColors.mossTint(dark), RoundedCornerShape(50))
                    .padding(horizontal = 8.dp, vertical = 2.dp),
            )
        }
    }
}
