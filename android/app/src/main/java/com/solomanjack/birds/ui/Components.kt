package com.solomanjack.birds.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.ErrorOutline
import androidx.compose.material.icons.filled.Pause
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material3.Icon
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.res.stringResource
import coil3.compose.AsyncImage
import com.solomanjack.birds.R
import com.solomanjack.birds.audio.AudioPlayer
import com.solomanjack.birds.data.AppLanguage
import com.solomanjack.birds.data.BirdCall
import com.solomanjack.birds.data.SpeciesSummary
import com.solomanjack.birds.theme.BirdsColors

/** Glass card matching the iOS 晨雾青谷 design (white 68% + blur look). */
@Composable
fun GlassCard(
    modifier: Modifier = Modifier,
    corner: Int = 20,
    content: @Composable () -> Unit,
) {
    val dark = isSystemInDarkTheme()
    Surface(
        modifier = modifier.border(
            1.dp,
            if (dark) Color(0x33FFFFFF) else BirdsColors.GlassBorder,
            RoundedCornerShape(corner.dp)
        ),
        shape = RoundedCornerShape(corner.dp),
        color = if (dark) BirdsColors.GlassDark else BirdsColors.Glass,
        shadowElevation = 6.dp,
    ) { content() }
}

@Composable
fun SpeciesRow(species: SpeciesSummary, onClick: () -> Unit) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clickable(onClick = onClick)
            .padding(horizontal = 12.dp, vertical = 8.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        AsyncImage(
            model = species.stickerUrl,
            contentDescription = null,
            modifier = Modifier
                .size(54.dp)
                .clip(RoundedCornerShape(10.dp))
                .background(Color(0xFFF4F8F5)),
            contentScale = ContentScale.Fit,
        )
        Spacer(Modifier.width(12.dp))
        Column(Modifier.weight(1f)) {
            Text(species.displayName, fontWeight = FontWeight.Bold, fontSize = 15.5.sp, color = BirdsColors.Ink)
            Text(
                species.scientificName,
                fontStyle = FontStyle.Italic, fontSize = 12.5.sp, color = BirdsColors.Sub,
            )
            Text(
                "${species.familyDisplay} · ${stringResource(R.string.recordings_count, species.xcCount)}",
                fontSize = 11.5.sp, color = BirdsColors.Sub,
            )
        }
    }
}

fun formatLength(sec: Double?): String {
    if (sec == null) return "—"
    val s = sec.toInt()
    return "%d:%02d".format(s / 60, s % 60)
}

/**
 * Recording row with in-place playback state — the same contract as iOS:
 * the play button toggles on the row, the active row highlights with a
 * progress line under its sonogram, failures show an error icon. There is
 * deliberately no bottom mini player.
 */
@Composable
fun CallRow(
    call: BirdCall,
    player: AudioPlayer,
    speciesName: String,
    onPlay: (BirdCall) -> Unit,
) {
    val nowPlaying by player.nowPlaying.collectAsState()
    val isPlaying by player.isPlaying.collectAsState()
    val loadFailed by player.loadFailed.collectAsState()
    val currentTime by player.currentTime.collectAsState()
    val duration by player.duration.collectAsState()

    val url = call.playUrl
    val isActive = url != null && nowPlaying?.url == url
    val dark = isSystemInDarkTheme()

    GlassCard(
        modifier = Modifier.fillMaxWidth(),
        corner = 14,
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .clickable(enabled = url != null) { onPlay(call) }
                .padding(10.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Box(
                modifier = Modifier
                    .width(96.dp)
                    .height(34.dp)
                    .clip(RoundedCornerShape(6.dp))
                    .background(BirdsColors.PlayerWell),
            ) {
                call.displaySonoUrl?.let {
                    AsyncImage(
                        model = it,
                        contentDescription = null,
                        modifier = Modifier.fillMaxWidth().height(34.dp),
                        contentScale = ContentScale.Crop,
                    )
                }
                if (isActive && duration > 0) {
                    LinearProgressIndicator(
                        progress = { (currentTime / duration).toFloat().coerceIn(0f, 1f) },
                        modifier = Modifier
                            .align(Alignment.BottomCenter)
                            .fillMaxWidth()
                            .height(2.5.dp),
                        color = BirdsColors.Amber,
                        trackColor = Color.Transparent,
                    )
                }
            }
            Spacer(Modifier.width(10.dp))
            Column(Modifier.weight(1f)) {
                Text(
                    call.callType?.takeIf { it.isNotBlank() } ?: if (AppLanguage.isChinese) "叫声" else "Call",
                    fontWeight = FontWeight.Bold, fontSize = 13.5.sp,
                    color = if (dark) BirdsColors.InkDark else BirdsColors.Ink,
                )
                Text(
                    listOfNotNull(
                        call.quality?.let { if (AppLanguage.isChinese) "质量 $it" else "Grade $it" },
                        formatLength(call.lengthSec),
                        call.country,
                    ).joinToString(" · "),
                    fontSize = 12.sp, color = BirdsColors.Sub,
                )
                if (!call.isMirrored && url != null) {
                    Text(if (AppLanguage.isChinese) "未镜像" else "Not mirrored", fontSize = 10.5.sp, color = BirdsColors.Amber)
                }
            }
            Box(
                modifier = Modifier
                    .size(38.dp)
                    .clip(CircleShape)
                    .border(1.5.dp, if (isActive) BirdsColors.Primary else BirdsColors.Sub, CircleShape)
                    .clickable(enabled = url != null) { onPlay(call) },
                contentAlignment = Alignment.Center,
            ) {
                when {
                    url == null -> Icon(
                        Icons.Filled.ErrorOutline, contentDescription = null,
                        tint = BirdsColors.Sub, modifier = Modifier.size(19.dp),
                    )
                    isActive && loadFailed -> Icon(
                        Icons.Filled.ErrorOutline, contentDescription = "加载失败",
                        tint = BirdsColors.Favorite, modifier = Modifier.size(19.dp),
                    )
                    isActive && isPlaying -> Icon(
                        Icons.Filled.Pause, contentDescription = "暂停",
                        tint = BirdsColors.Primary, modifier = Modifier.size(20.dp),
                    )
                    else -> Icon(
                        Icons.Filled.PlayArrow, contentDescription = "播放",
                        tint = if (isActive) BirdsColors.Primary else BirdsColors.Sub,
                        modifier = Modifier.size(20.dp),
                    )
                }
            }
        }
    }
}

/** Builds the NowPlaying payload for a call, shared by all surfaces. */
fun AudioPlayer.playCall(call: BirdCall, speciesName: String) {
    val url = call.playUrl ?: return
    play(
        AudioPlayer.NowPlaying(
            url = url,
            title = speciesName,
            subtitle = call.callType ?: "",
            sonoUrl = call.displaySonoUrl,
            speciesId = call.speciesId,
        )
    )
}
