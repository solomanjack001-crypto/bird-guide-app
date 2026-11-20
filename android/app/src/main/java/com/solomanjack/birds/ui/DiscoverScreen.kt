package com.solomanjack.birds.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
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
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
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
import com.solomanjack.birds.data.BirdCall
import com.solomanjack.birds.data.BirdsApi
import com.solomanjack.birds.data.SpeciesSummary
import com.solomanjack.birds.theme.BirdsColors
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale

@Composable
fun DiscoverScreen(app: BirdsApp, onOpenSpecies: (String) -> Unit) {
    val repo = remember { app.repository() }
    var daily by remember { mutableStateOf<SpeciesSummary?>(null) }
    var dailyCall by remember { mutableStateOf<BirdCall?>(null) }
    var popular by remember { mutableStateOf<List<SpeciesSummary>>(emptyList()) }

    LaunchedEffect(Unit) {
        withContext(Dispatchers.IO) {
            popular = repo.popular(12)
            val id = BirdsApi.dailyBirdSpeciesId()
            if (id != null) {
                daily = repo.speciesById(id)
                dailyCall = repo.bestCall(id)
            }
        }
    }

    val hour = Calendar.getInstance().get(Calendar.HOUR_OF_DAY)
    val greeting = stringResource(
        when {
            hour < 12 -> R.string.greet_morning
            hour < 18 -> R.string.greet_afternoon
            else -> R.string.greet_evening
        }
    )
    val dateLine = SimpleDateFormat("EEEE, MMMM d", Locale.getDefault())
        .format(Calendar.getInstance().time)

    LazyColumn(
        modifier = Modifier.fillMaxSize(),
        contentPadding = PaddingValues(20.dp),
        verticalArrangement = Arrangement.spacedBy(18.dp),
    ) {
        item {
            Column {
                Text(dateLine.uppercase(), fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = BirdsColors.Primary)
                Spacer(Modifier.height(4.dp))
                Text(greeting, fontSize = 26.sp, fontWeight = FontWeight.ExtraBold, color = BirdsColors.Ink)
            }
        }

        daily?.let { bird ->
            item {
                DailyCard(bird, dailyCall, app) { onOpenSpecies(bird.id) }
            }
        }

        if (popular.isNotEmpty()) {
            item {
                Text(
                    stringResource(R.string.popular_sounds),
                    fontSize = 18.sp, fontWeight = FontWeight.ExtraBold, color = BirdsColors.Ink,
                )
            }
            item {
                LazyRow(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    items(popular) { sp ->
                        Column(
                            modifier = Modifier
                                .width(128.dp)
                                .clickable { onOpenSpecies(sp.id) },
                        ) {
                            AsyncImage(
                                model = sp.stickerUrl,
                                contentDescription = null,
                                modifier = Modifier
                                    .size(128.dp)
                                    .clip(RoundedCornerShape(18.dp))
                                    .background(Color(0xFFF4F8F5)),
                                contentScale = ContentScale.Fit,
                            )
                            Spacer(Modifier.height(6.dp))
                            Text(sp.displayName, fontWeight = FontWeight.Bold, fontSize = 14.sp, color = BirdsColors.Ink, maxLines = 1)
                            Text(
                                stringResource(R.string.recordings_count, sp.xcCount),
                                fontSize = 11.5.sp, color = BirdsColors.Sub,
                            )
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun DailyCard(bird: SpeciesSummary, call: BirdCall?, app: BirdsApp, onClick: () -> Unit) {
    val player = app.audioPlayer
    val nowPlaying by player.nowPlaying.collectAsState()
    val isPlaying by player.isPlaying.collectAsState()
    val isActive = call?.playUrl != null && nowPlaying?.url == call.playUrl

    Box(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(26.dp))
            .background(BirdsColors.heroBrush)
            .clickable(onClick = onClick)
            .padding(18.dp),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Column(Modifier.weight(1f)) {
                Text(
                    stringResource(R.string.sound_of_the_day),
                    fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = Color(0xCCFFFFFF),
                )
                Spacer(Modifier.height(6.dp))
                Text(bird.displayName, fontSize = 22.sp, fontWeight = FontWeight.ExtraBold, color = Color.White)
                Text(bird.scientificName, fontSize = 14.sp, fontStyle = FontStyle.Italic, color = Color(0xDDFFFFFF))
                Spacer(Modifier.height(14.dp))
                val playableCall = call?.takeIf { it.playUrl != null }
                if (playableCall != null) {
                    Box(
                        modifier = Modifier
                            .size(46.dp)
                            .clip(CircleShape)
                            .background(Color.White)
                            .clickable { player.playCall(playableCall, bird.displayName) },
                        contentAlignment = Alignment.Center,
                    ) {
                        Icon(
                            if (isActive && isPlaying) Icons.Filled.Pause else Icons.Filled.PlayArrow,
                            contentDescription = null,
                            tint = BirdsColors.PrimaryDeep,
                            modifier = Modifier.size(26.dp),
                        )
                    }
                }
            }
            AsyncImage(
                model = bird.stickerUrl,
                contentDescription = null,
                modifier = Modifier.size(118.dp),
                contentScale = ContentScale.Fit,
            )
        }
    }
}
