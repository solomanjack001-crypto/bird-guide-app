package com.solomanjack.birds.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.ErrorOutline
import androidx.compose.material.icons.filled.Pause
import androidx.compose.material.icons.filled.PauseCircleFilled
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material.icons.filled.PlayCircleOutline
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import android.widget.ImageView
import androidx.compose.ui.viewinterop.AndroidView
import com.bumptech.glide.Glide
import com.solomanjack.birds.R
import com.solomanjack.birds.audio.AudioPlayer
import com.solomanjack.birds.data.AppLanguage
import com.solomanjack.birds.data.BirdCall
import com.solomanjack.birds.data.SpeciesSummary
import com.solomanjack.birds.theme.BirdsColors

/**
 * Shared components, ported from iOS Components.swift / Theme.swift with
 * the mock's exact metrics. If a number looks arbitrary, it comes from
 * there — change both sides together.
 */

/** Glass card: fill white 68% (dark 8%), 1.5dp white rim, teal-tinted
 *  soft shadow. iOS blurs the backdrop; the translucent fill over the
 *  mint stage is the approximation there too. */
@Composable
fun GlassCard(
    modifier: Modifier = Modifier,
    radius: Int = 20,
    content: @Composable () -> Unit,
) {
    val dark = isSystemInDarkTheme()
    val shape = RoundedCornerShape(radius.dp)
    Box(
        modifier = modifier
            .shadow(
                elevation = 12.dp, shape = shape,
                ambientColor = BirdsColors.GlassShadow,
                spotColor = BirdsColors.GlassShadow,
            )
            .background(BirdsColors.glassFill(dark), shape)
            .border(1.5.dp, BirdsColors.glassBorder(dark), shape)
            .clip(shape),
    ) { content() }
}

/** Solid capsule badge (iOS Badge): 11pt medium, padding 8x4. */
@Composable
fun Badge(text: String, fill: Color, foreground: Color = Color.White) {
    Text(
        text,
        fontSize = 11.sp, fontWeight = FontWeight.Medium, color = foreground,
        modifier = Modifier
            .background(fill, RoundedCornerShape(50))
            .padding(horizontal = 8.dp, vertical = 4.dp),
    )
}

/** Tinted pill used on the detail header: bold 11pt text on a 14% tint,
 *  padding 12x4. */
@Composable
fun TintPill(text: String, color: Color) {
    Text(
        text,
        fontSize = 11.sp, fontWeight = FontWeight.Bold, color = color,
        modifier = Modifier
            .background(color.copy(alpha = 0.14f), RoundedCornerShape(50))
            .padding(horizontal = 12.dp, vertical = 4.dp),
    )
}

/** Section header (iOS SectionTitle): 18 bold ink. */
@Composable
fun SectionTitle(text: String, modifier: Modifier = Modifier) {
    val dark = isSystemInDarkTheme()
    Text(
        text, fontSize = 18.sp, fontWeight = FontWeight.Bold,
        color = BirdsColors.ink(dark), modifier = modifier,
    )
}

/** Sticker in its white "pressed sticker" container (iOS StickerView):
 *  corner radius = size x 0.28, hairline rim, image inset 8%. */
/**
 * Image loading via Glide (泉 2026-11-20: third-party loader for its
 * memory + disk cache). Glide's official Compose artifact only ships
 * against Glide 5.x, which our pinned toolchain (AGP 8.8) cannot take,
 * so this is a thin wrapper over the classic view target: Glide sizes,
 * downsamples, caches and cancels per ImageView natively.
 * [errorModel] is loaded if [model] fails (thumbnail -> full image).
 */
@Composable
fun GlideImage(
    model: String?,
    contentDescription: String?,
    modifier: Modifier = Modifier,
    contentScale: ContentScale = ContentScale.Fit,
    errorModel: String? = null,
    placeholderRes: Int? = null,
) {
    AndroidView(
        factory = { ctx ->
            ImageView(ctx).apply {
                scaleType = when (contentScale) {
                    ContentScale.Crop -> ImageView.ScaleType.CENTER_CROP
                    ContentScale.FillBounds -> ImageView.ScaleType.FIT_XY
                    else -> ImageView.ScaleType.FIT_CENTER
                }
            }
        },
        update = { view ->
            view.contentDescription = contentDescription
            var request = Glide.with(view).load(model)
            if (placeholderRes != null) {
                request = request.placeholder(placeholderRes).fallback(placeholderRes)
            }
            if (errorModel != null && errorModel != model) {
                var fallback = Glide.with(view).load(errorModel)
                if (placeholderRes != null) {
                    fallback = fallback.placeholder(placeholderRes).error(placeholderRes)
                }
                request = request.error(fallback)
            }
            request.into(view)
        },
        modifier = modifier,
    )
}

@Composable
fun StickerView(url: String?, size: Int = 56) {
    val dark = isSystemInDarkTheme()
    val shape = RoundedCornerShape((size * 0.28).dp)
    Box(
        modifier = Modifier
            .size(size.dp)
            .background(BirdsColors.stickerBack(dark), shape)
            .border(1.dp, BirdsColors.hairline(dark), shape)
            .clip(shape),
        contentAlignment = Alignment.Center,
    ) {
        if (url != null) {
            GlideImage(
                model = url.replace("/birds/stickers/", "/birds/stickers-thumb/"),
                errorModel = url,
                placeholderRes = R.drawable.ic_placeholder_bird,
                contentDescription = null,
                modifier = Modifier
                    .fillMaxWidth()
                    .fillMaxHeight()
                    .padding((size * 0.08).dp),
                contentScale = ContentScale.Fit,
            )
        }
    }
}

/** Raw sticker cutout, no container (iOS CutoutView). */
@Composable
fun CutoutImage(url: String?, height: Int, modifier: Modifier = Modifier) {
    if (url != null) {
        GlideImage(
            model = url,
            contentDescription = null,
            modifier = modifier.height(height.dp),
            contentScale = ContentScale.Fit,
            placeholderRes = R.drawable.ic_placeholder_bird,
        )
    } else {
        Box(modifier.height(height.dp))
    }
}

/** Grid card for the taxonomy browser (iOS SpeciesGridCard). */
@Composable
fun SpeciesGridCard(species: SpeciesSummary, modifier: Modifier = Modifier, onClick: () -> Unit) {
    val dark = isSystemInDarkTheme()
    GlassCard(modifier = modifier.clickable(onClick = onClick), radius = 20) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 10.dp, vertical = 14.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            CutoutImage(species.stickerUrl, height = 78)
            Text(
                species.displayName,
                fontSize = 14.sp, fontWeight = FontWeight.Bold,
                color = BirdsColors.ink(dark),
                maxLines = 1, overflow = TextOverflow.Ellipsis,
                modifier = Modifier.padding(top = 8.dp),
            )
            Text(
                species.scientificName,
                fontSize = 10.5.sp, fontStyle = FontStyle.Italic,
                color = BirdsColors.inkSub(dark),
                maxLines = 1, overflow = TextOverflow.Ellipsis,
                modifier = Modifier.padding(top = 1.dp),
            )
            if (species.displayCallCount > 0) {
                Text(
                    pluralStringResource(R.plurals.recordings_count, species.displayCallCount, species.displayCallCount),
                    fontSize = 10.sp, fontWeight = FontWeight.Bold,
                    color = BirdsColors.mossDeep(dark),
                    modifier = Modifier
                        .padding(top = 7.dp)
                        .background(BirdsColors.mossTint(dark), RoundedCornerShape(50))
                        .padding(horizontal = 8.dp, vertical = 2.dp),
                )
            } else if (species.iucn != null) {
                Box(Modifier.padding(top = 7.dp)) {
                    Badge(iucnLabelText(species.iucn), BirdsColors.iucn(species.iucn))
                }
            }
        }
    }
}

/** List card with inline play (iOS SpeciesListRow). */
@Composable
fun SpeciesListRow(
    species: SpeciesSummary,
    isPlayingThis: Boolean,
    onPlayBest: (() -> Unit)?,
    onClick: () -> Unit,
) {
    val dark = isSystemInDarkTheme()
    GlassCard(modifier = Modifier.fillMaxWidth().clickable(onClick = onClick), radius = 16) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .heightIn(min = 72.dp)
                .padding(horizontal = 12.dp, vertical = 8.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            StickerView(species.stickerUrl, size = 56)
            Spacer(Modifier.width(12.dp))
            Column(Modifier.weight(1f)) {
                Text(
                    species.displayName,
                    fontSize = 17.sp, fontWeight = FontWeight.SemiBold,
                    color = BirdsColors.ink(dark),
                    maxLines = 1, overflow = TextOverflow.Ellipsis,
                )
                Text(
                    species.scientificName,
                    fontSize = 15.sp, fontStyle = FontStyle.Italic,
                    color = BirdsColors.inkSub(dark),
                    maxLines = 1, overflow = TextOverflow.Ellipsis,
                )
                Text(
                    species.familyDisplay,
                    fontSize = 12.sp, color = BirdsColors.inkSub(dark),
                    maxLines = 1, overflow = TextOverflow.Ellipsis,
                )
            }
            if (species.iucn != null) {
                Badge(iucnLabelText(species.iucn), BirdsColors.iucn(species.iucn))
                Spacer(Modifier.width(8.dp))
            }
            if (species.hasCalls && onPlayBest != null) {
                Box(
                    modifier = Modifier
                        .size(40.dp)
                        .clickable(onClick = onPlayBest),
                    contentAlignment = Alignment.Center,
                ) {
                    Icon(
                        if (isPlayingThis) Icons.Filled.PauseCircleFilled else Icons.Filled.PlayCircleOutline,
                        contentDescription = null,
                        tint = BirdsColors.moss(dark),
                        modifier = Modifier.size(30.dp),
                    )
                }
            }
        }
    }
}

/** Selectable capsule chip (habitat / order pills): 12.5 semibold,
 *  padding 16x8; selected = moss fill, else glass + moss hairline. */
@Composable
fun PillChip(text: String, selected: Boolean, onClick: () -> Unit) {
    val dark = isSystemInDarkTheme()
    val shape = RoundedCornerShape(50)
    Box(
        modifier = Modifier
            .background(if (selected) BirdsColors.moss(dark) else BirdsColors.glassFill(dark), shape)
            .then(
                if (selected) Modifier
                else Modifier.border(1.dp, BirdsColors.moss(dark).copy(alpha = 0.22f), shape)
            )
            .clip(shape)
            .clickable(onClick = onClick)
            .padding(horizontal = 16.dp, vertical = 8.dp),
    ) {
        Text(
            text, fontSize = 12.5.sp, fontWeight = FontWeight.SemiBold,
            color = if (selected) Color.White else BirdsColors.mossDeep(dark),
            maxLines = 1, softWrap = false,
        )
    }
}

fun formatLength(sec: Double?): String {
    if (sec == null) return "—"
    val s = sec.toInt()
    return "%d:%02d".format(s / 60, s % 60)
}

/** IUCN badge label: "LC 无危" / "LC Least Concern" (subset for M1;
 *  the full table arrives with the 27-language generation). */
fun iucnLabelText(code: String?): String {
    val c = code?.uppercase() ?: return ""
    val zh = AppLanguage.isChinese
    val name = when (c) {
        "LC" -> if (zh) "无危" else "Least Concern"
        "NT" -> if (zh) "近危" else "Near Threatened"
        "VU" -> if (zh) "易危" else "Vulnerable"
        "EN" -> if (zh) "濒危" else "Endangered"
        "CR" -> if (zh) "极危" else "Critically Endangered"
        "EW" -> if (zh) "野外灭绝" else "Extinct in the Wild"
        "EX" -> if (zh) "灭绝" else "Extinct"
        else -> return c
    }
    return "$c $name"
}

/**
 * Recording row (iOS CallRow): 96x30 sonogram strip on the dark well,
 * type + meta, 36dp circular play button. Playback state lives on the
 * row: active row is tinted, its button fills moss, and an amber
 * progress line runs under the sonogram. No bottom player bar.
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
    val dark = isSystemInDarkTheme()

    val url = call.playUrl
    val isActive = url != null && nowPlaying?.url == url
    val shape = RoundedCornerShape(18.dp)

    Box(
        modifier = Modifier
            .fillMaxWidth()
            .shadow(
                elevation = 12.dp, shape = shape,
                ambientColor = BirdsColors.GlassShadow,
                spotColor = BirdsColors.GlassShadow,
            )
            .background(
                if (isActive) BirdsColors.mossTint(dark).copy(alpha = 0.55f)
                else BirdsColors.glassFill(dark),
                shape,
            )
            .border(1.5.dp, BirdsColors.glassBorder(dark), shape)
            .clip(shape)
            .clickable(enabled = url != null) { onPlay(call) },
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 12.dp, vertical = 10.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            // Sonogram strip 96x30 with the amber progress line.
            Box(
                modifier = Modifier
                    .width(96.dp)
                    .height(30.dp)
                    .clip(RoundedCornerShape(6.dp))
                    .background(BirdsColors.PlayerWell),
            ) {
                call.displaySonoUrl?.let {
                    GlideImage(
                        model = it,
                        contentDescription = null,
                        modifier = Modifier.fillMaxWidth().height(30.dp),
                        contentScale = ContentScale.Crop,
                    )
                }
                if (isActive && duration > 0) {
                    Box(
                        modifier = Modifier
                            .align(Alignment.BottomStart)
                            .fillMaxWidth((currentTime / duration).toFloat().coerceIn(0f, 1f))
                            .height(2.5.dp)
                            .background(BirdsColors.ochre(dark)),
                    )
                }
            }
            Spacer(Modifier.width(12.dp))
            Column(Modifier.weight(1f)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(
                        call.callType?.takeIf { it.isNotBlank() }
                            ?: if (AppLanguage.isChinese) "叫声" else "Call",
                        fontWeight = FontWeight.Bold, fontSize = 13.sp,
                        color = BirdsColors.ink(dark),
                        maxLines = 1, overflow = TextOverflow.Ellipsis,
                    )
                    if (call.isFeatured) {
                        Spacer(Modifier.width(6.dp))
                        Badge(
                            if (AppLanguage.isChinese) "精选" else "Featured",
                            BirdsColors.ochre(dark),
                        )
                    }
                }
                Text(
                    listOfNotNull(
                        call.quality?.let { if (AppLanguage.isChinese) "$it 级" else "Grade $it" },
                        formatLength(call.lengthSec),
                        call.country,
                        if (call.source == "inaturalist") "iNaturalist" else null,
                    ).joinToString(" · "),
                    fontSize = 11.sp, color = BirdsColors.inkSub(dark),
                    maxLines = 1, overflow = TextOverflow.Ellipsis,
                )
            }
            Spacer(Modifier.width(4.dp))
            // 36dp circular play button.
            Box(
                modifier = Modifier
                    .size(36.dp)
                    .alpha(if (url == null) 0.35f else 1f)
                    .background(
                        if (isActive) BirdsColors.moss(dark) else BirdsColors.card(dark),
                        CircleShape,
                    )
                    .then(
                        if (isActive) Modifier
                        else Modifier.border(1.5.dp, BirdsColors.moss(dark), CircleShape)
                    )
                    .clip(CircleShape)
                    .clickable(enabled = url != null) { onPlay(call) },
                contentAlignment = Alignment.Center,
            ) {
                val tint = if (isActive) Color.White else BirdsColors.moss(dark)
                when {
                    isActive && loadFailed -> Icon(
                        Icons.Filled.ErrorOutline, contentDescription = null,
                        tint = tint, modifier = Modifier.size(18.dp),
                    )
                    isActive && isPlaying -> Icon(
                        Icons.Filled.Pause, contentDescription = null,
                        tint = tint, modifier = Modifier.size(18.dp),
                    )
                    else -> Icon(
                        Icons.Filled.PlayArrow, contentDescription = null,
                        tint = tint, modifier = Modifier.size(18.dp),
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
