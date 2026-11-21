package com.solomanjack.birds.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.ArrowBack
import androidx.compose.material.icons.filled.Favorite
import androidx.compose.material.icons.filled.FavoriteBorder
import androidx.compose.material.icons.filled.Pause
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Slider
import androidx.compose.material3.SliderDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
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
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.solomanjack.birds.BirdsApp
import com.solomanjack.birds.R
import com.solomanjack.birds.data.BirdCall
import com.solomanjack.birds.data.FavoritesStore
import com.solomanjack.birds.data.SpeciesSummary
import com.solomanjack.birds.theme.BirdsColors

/** Hand-off slot for the full player (set by the detail page right
 *  before navigating; avoids encoding a whole call into the route). */
object PlayerHandoff {
    var call: BirdCall? = null
    var species: SpeciesSummary? = null
}

/** Full player screen (iOS PlayerView parity): big sonogram, seek
 *  slider, call metadata, species favorite toggle. */
@Composable
fun PlayerScreen(app: BirdsApp, onBack: () -> Unit) {
    val dark = isSystemInDarkTheme()
    val context = LocalContext.current
    val call = PlayerHandoff.call
    val species = PlayerHandoff.species
    if (call == null || species == null) {
        LaunchedBack(onBack)
        return
    }
    val player = app.audioPlayer
    // Page-scoped playback （泉 2026-11-20): backing out of the
    // full player pauses the recording it was playing.
    DisposableEffect(Unit) {
        onDispose { player.pause() }
    }
    val favorites = remember { FavoritesStore(context) }
    var isFav by remember { mutableStateOf(favorites.contains(species.id)) }
    val nowPlaying by player.nowPlaying.collectAsState()
    val isPlaying by player.isPlaying.collectAsState()
    val loadFailed by player.loadFailed.collectAsState()
    val currentTime by player.currentTime.collectAsState()
    val duration by player.duration.collectAsState()
    val active = nowPlaying?.url == call.playUrl
    var scrubbing by remember { mutableStateOf<Float?>(null) }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(horizontal = 24.dp),
    ) {
        Row(
            modifier = Modifier.fillMaxWidth().padding(top = 8.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            GlassCircleButton(onClick = onBack) {
                Icon(Icons.Filled.ArrowBack, contentDescription = null,
                    tint = BirdsColors.ink(dark), modifier = Modifier.size(20.dp))
            }
            Spacer(Modifier.weight(1f))
            GlassCircleButton(onClick = { isFav = favorites.toggle(species.id) }) {
                Icon(
                    if (isFav) Icons.Filled.Favorite else Icons.Filled.FavoriteBorder,
                    contentDescription = null,
                    tint = if (isFav) BirdsColors.Heart else BirdsColors.inkSub(dark),
                    modifier = Modifier.size(20.dp),
                )
            }
        }
        Spacer(Modifier.height(16.dp))
        Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) {
            CutoutImage(species.stickerUrl, height = 170)
        }
        Text(
            species.displayName,
            fontSize = 24.sp, fontWeight = FontWeight.ExtraBold,
            color = BirdsColors.ink(dark),
            modifier = Modifier.padding(top = 14.dp),
        )
        Text(
            species.scientificName,
            fontSize = 13.sp, fontStyle = FontStyle.Italic,
            color = BirdsColors.inkSub(dark),
            modifier = Modifier.padding(top = 2.dp),
        )
        Spacer(Modifier.height(18.dp))

        // Sonogram panel: the dark well backs the sonogram image
        // only; the frame animation gets NO background （泉
        // 2026-11-21) — just green bars on the player surface.
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .height(120.dp)
                .background(
                    if (call.displaySonoUrl != null) BirdsColors.PlayerWell
                    else Color.Transparent,
                    RoundedCornerShape(20.dp),
                )
                .clip(RoundedCornerShape(20.dp)),
        ) {
            val sono = call.displaySonoUrl
            if (sono != null) {
                GlideImage(
                    model = sono,
                    contentDescription = null,
                    modifier = Modifier.fillMaxSize(),
                    contentScale = ContentScale.FillBounds,
                    seed = sono,
                    showPlaceholder = false,
                )
            } else {
                // Non-mirrored recording: native bars (bounce while
                // playing, played fraction in ochre) instead of an
                // image （泉 2026-11-21).
                val barProgress = if (duration > 0) {
                    (currentTime / duration).toFloat().coerceIn(0f, 1f)
                } else 0f
                val barSeed = (call.playUrl ?: call.id.toString()).hashCode()
                if (isPlaying) {
                    AnimatedSonoBars(
                        seedKey = barSeed, barCount = 56,
                        tinted = BirdsColors.moss(dark),
                        base = Color(0xFF74C69D).copy(alpha = 0.35f),
                        modifier = Modifier.fillMaxSize()
                            .padding(horizontal = 14.dp, vertical = 18.dp),
                        progress = barProgress,
                    )
                } else {
                    SonoBars(
                        seedKey = barSeed, barCount = 56,
                        tinted = BirdsColors.moss(dark),
                        base = Color(0xFF74C69D).copy(alpha = 0.35f),
                        modifier = Modifier.fillMaxSize()
                            .padding(horizontal = 14.dp, vertical = 18.dp),
                        progress = barProgress,
                    )
                }
            }
            if (active && duration > 0) {
                Box(
                    modifier = Modifier
                        .fillMaxWidth((currentTime / duration).toFloat().coerceIn(0f, 1f))
                        .height(2.5.dp)
                        .align(Alignment.BottomStart)
                        .background(BirdsColors.Ochre),
                )
            }
        }
        Spacer(Modifier.height(10.dp))

        Slider(
            value = scrubbing ?: if (active && duration > 0) {
                (currentTime / duration).toFloat().coerceIn(0f, 1f)
            } else 0f,
            onValueChange = { scrubbing = it },
            onValueChangeFinished = {
                val frac = scrubbing
                if (frac != null && duration > 0) player.seekTo(frac * duration)
                scrubbing = null
            },
            enabled = active && duration > 0,
            colors = SliderDefaults.colors(
                thumbColor = BirdsColors.mossDeep(dark),
                activeTrackColor = BirdsColors.moss(dark),
            ),
        )
        Row(Modifier.fillMaxWidth()) {
            Text(formatTime(if (active) currentTime else 0.0), fontSize = 11.sp,
                color = BirdsColors.inkSub(dark))
            Spacer(Modifier.weight(1f))
            Text(formatTime(if (active) duration else (call.lengthSec ?: 0.0)),
                fontSize = 11.sp, color = BirdsColors.inkSub(dark))
        }
        Spacer(Modifier.height(8.dp))
        Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) {
            Box(
                modifier = Modifier
                    .size(68.dp)
                    .shadow(10.dp, CircleShape)
                    .background(
                        if (loadFailed && active) BirdsColors.Danger
                        else BirdsColors.mossDeep(dark),
                        CircleShape,
                    )
                    .clip(CircleShape),
                contentAlignment = Alignment.Center,
            ) {
                IconButton(onClick = {
                    if (active) player.togglePlayPause() else player.playCall(call, species.displayName)
                }) {
                    Icon(
                        if (active && isPlaying) Icons.Filled.Pause else Icons.Filled.PlayArrow,
                        contentDescription = null, tint = Color.White,
                        modifier = Modifier.size(32.dp),
                    )
                }
            }
        }
        Spacer(Modifier.height(20.dp))

        GlassCard(Modifier.fillMaxWidth(), radius = 20) {
            Column(Modifier.padding(16.dp)) {
                MetaLine(stringResource(R.string.meta_type), call.callType ?: "—", dark)
                MetaLine(stringResource(R.string.meta_recordist),
                    call.recordist ?: stringResource(R.string.quiz_unknown), dark)
                MetaLine(stringResource(R.string.meta_country), call.country ?: "—", dark)
                MetaLine(stringResource(R.string.meta_license), call.license ?: "—", dark)
            }
        }
        Spacer(Modifier.height(24.dp))
    }
}

@Composable
private fun LaunchedBack(onBack: () -> Unit) {
    androidx.compose.runtime.LaunchedEffect(Unit) { onBack() }
}

@Composable
private fun MetaLine(label: String, value: String, dark: Boolean) {
    Row(Modifier.fillMaxWidth().padding(vertical = 3.dp)) {
        Text(label, fontSize = 12.sp, color = BirdsColors.inkSub(dark),
            modifier = Modifier.size(width = 64.dp, height = 18.dp))
        Text(value, fontSize = 12.5.sp, color = BirdsColors.ink(dark),
            fontWeight = FontWeight.Medium)
    }
}

private fun formatTime(sec: Double): String {
    val total = sec.toInt().coerceAtLeast(0)
    return "%d:%02d".format(total / 60, total % 60)
}
