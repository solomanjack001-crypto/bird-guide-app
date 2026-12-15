package com.solomanjack.birds.ui

import androidx.compose.foundation.Canvas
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
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.ErrorOutline
import androidx.compose.material.icons.filled.OpenInFull
import androidx.compose.material.icons.filled.Pause
import androidx.compose.material.icons.filled.PauseCircleFilled
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material.icons.filled.PlayCircleOutline
import androidx.compose.material3.CircularProgressIndicator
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
import com.solomanjack.birds.data.OwnStickers
import com.solomanjack.birds.data.SpeciesSummary
import com.solomanjack.birds.theme.BirdsColors
import android.graphics.drawable.Drawable
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Image
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.unit.Dp
import com.bumptech.glide.load.DataSource
import com.bumptech.glide.load.engine.GlideException
import com.bumptech.glide.request.RequestListener
import com.bumptech.glide.request.target.Target
import com.bumptech.glide.signature.ObjectKey
import kotlinx.coroutines.delay

/**
 * Shared components, ported from iOS Components.swift / Theme.swift with
 * the mock's exact metrics. If a number looks arbitrary, it comes from
 * there — change both sides together.
 */

/**
 * Spring pop scale for micro-interactions: whenever [active] flips,
 * the target jumps to [peak] for a beat, then springs back to 1 with
 * a bouncy overshoot. First composition never pops. With
 * [popOnTrueOnly] only the false -> true edge pops (quiz feedback).
 * Pure graphicsLayer scale — never affects layout.
 */
@Composable
internal fun rememberSpringPopScale(
    active: Boolean,
    peak: Float = 1.3f,
    popOnTrueOnly: Boolean = false,
): Float {
    var target by remember { mutableFloatStateOf(1f) }
    var first by remember { mutableStateOf(true) }
    // Arm after a beat so async state loads landing right after
    // first composition (favorite/seen lookups) don't pop on entry.
    var armed by remember { mutableStateOf(false) }
    LaunchedEffect(Unit) {
        delay(400)
        armed = true
    }
    LaunchedEffect(active) {
        if (first) {
            first = false
            return@LaunchedEffect
        }
        if (!armed) return@LaunchedEffect
        if (popOnTrueOnly && !active) return@LaunchedEffect
        target = peak
        delay(90)
        target = 1f
    }
    val scale by animateFloatAsState(
        targetValue = target,
        animationSpec = spring(
            dampingRatio = Spring.DampingRatioMediumBouncy,
            stiffness = Spring.StiffnessMedium,
        ),
        label = "spring-pop",
    )
    return scale
}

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
/**
 * Unified image placeholder (V1 mist silhouette, spec by 泉
 * 2026-11-20): pale mist gradient + the icon kingfisher as a mist
 * silhouette, breathing slowly, with a diagonal sheen sweeping
 * across. Rotation and sheen phase vary per species (seeded) so a
 * grid of placeholders never looks stamped.
 */
@Composable
fun BirdPlaceholder(seed: String, ratio: Float, modifier: Modifier = Modifier) {
    val hash01 = (kotlin.math.abs(seed.hashCode()) % 1000) / 1000f
    val breathe = rememberInfiniteTransition(label = "ph-breathe")
    val breatheAlpha by breathe.animateFloat(
        initialValue = 0.42f, targetValue = 0.60f,
        animationSpec = infiniteRepeatable(
            tween(1800, easing = FastOutSlowInEasing), RepeatMode.Reverse),
        label = "ph-alpha",
    )
    val breatheScale by breathe.animateFloat(
        initialValue = 1f, targetValue = 1.03f,
        animationSpec = infiniteRepeatable(
            tween(1800, easing = FastOutSlowInEasing), RepeatMode.Reverse),
        label = "ph-scale",
    )
    val sweep = remember(seed) { Animatable(-0.45f) }
    LaunchedEffect(seed) {
        delay((hash01 * 2000).toLong())
        while (true) {
            sweep.animateTo(1.30f, tween(1320, easing = FastOutSlowInEasing))
            sweep.snapTo(-0.45f)
            delay(1080)
        }
    }
    val gradient = Brush.linearGradient(
        colorStops = arrayOf(
            0f to Color(0xFFE9F6F1),
            0.48f to Color(0xFFD8EEE7),
            1f to Color(0xFFCFEAE2),
        ),
    )
    BoxWithConstraints(
        modifier = modifier
            .background(gradient)
            .clipToBounds(),
    ) {
        val side = minOf(maxWidth, maxHeight)
        Image(
            painter = painterResource(R.drawable.bird_sil_mist),
            contentDescription = null,
            modifier = Modifier
                .align(Alignment.Center)
                .width(side * ratio)
                .graphicsLayer {
                    alpha = breatheAlpha
                    scaleX = breatheScale
                    scaleY = breatheScale
                    rotationZ = (hash01 - 0.5f) * 16f
                },
        )
        Box(
            modifier = Modifier
                .fillMaxSize()
                .drawWithContent {
                    drawContent()
                    val bandW = size.width * 0.34f
                    val bandLeft = sweep.value * size.width
                    with(drawContext.canvas) {
                        save()
                        translate(bandLeft, -size.height * 0.45f)
                        skew(-0.32f, 0f)
                        drawRect(
                            brush = Brush.horizontalGradient(
                                listOf(
                                    Color.Transparent,
                                    Color.White.copy(alpha = 0.55f),
                                    Color.Transparent,
                                ),
                            ),
                            size = Size(bandW, size.height * 1.9f),
                        )
                        restore()
                    }
                },
        )
    }
}

/**
 * Image loading via Glide (memory + disk cache, downsampling) with
 * the unified BirdPlaceholder behind the image until it is ready.
 * The classic view target handles sizing and cancel-on-recycle;
 * [errorModel] is loaded if the primary model fails.
 */
@Composable
fun GlideImage(
    model: String?,
    contentDescription: String?,
    modifier: Modifier = Modifier,
    contentScale: ContentScale = ContentScale.Fit,
    errorModel: String? = null,
    seed: String? = null,
    placeholderRatio: Float = 0.78f,
    showPlaceholder: Boolean = true,
    showRetry: Boolean = false,
    imagePadding: Dp = 0.dp,
) {
    var loaded by remember(model, errorModel) { mutableStateOf(false) }
    var failed by remember(model, errorModel) { mutableStateOf(false) }
    var attempt by remember(model, errorModel) { mutableIntStateOf(0) }
    val dark = isSystemInDarkTheme()
    Box(modifier) {
        if (showPlaceholder && !loaded) {
            BirdPlaceholder(
                seed = seed ?: model ?: "none",
                ratio = placeholderRatio,
                modifier = Modifier.fillMaxSize(),
            )
        }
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
                val key = "$model|$errorModel|$attempt"
                if (view.tag != key) {
                    view.tag = key
                    fun listener(markFailed: Boolean) = object : RequestListener<Drawable> {
                        override fun onResourceReady(
                            resource: Drawable, m: Any, target: Target<Drawable>,
                            dataSource: DataSource, isFirstResource: Boolean,
                        ): Boolean {
                            loaded = true
                            failed = false
                            return false
                        }

                        override fun onLoadFailed(
                            e: GlideException?, m: Any?, target: Target<Drawable>,
                            isFirstResource: Boolean,
                        ): Boolean {
                            if (markFailed) failed = true
                            return false
                        }
                    }
                    var request = Glide.with(view).load(model).listener(listener(errorModel == null))
                    if (errorModel != null && errorModel != model) {
                        val fallback = Glide.with(view).load(errorModel).listener(listener(true))
                        request = request.error(fallback)
                    }
                    if (attempt > 0) {
                        request = request.skipMemoryCache(true)
                            .signature(ObjectKey(System.currentTimeMillis()))
                    }
                    request.into(view)
                }
            },
            modifier = Modifier.fillMaxSize().padding(imagePadding),
        )
        if (failed && showRetry) {
            Box(
                modifier = Modifier
                    .align(Alignment.BottomCenter)
                    .padding(bottom = 6.dp)
                    .background(Color.White.copy(alpha = 0.88f), RoundedCornerShape(percent = 50))
                    .clickable {
                        failed = false
                        attempt += 1
                    }
                    .padding(horizontal = 9.dp, vertical = 3.5.dp),
            ) {
                Text(
                    stringResource(R.string.retry),
                    fontSize = 10.5.sp, fontWeight = FontWeight.SemiBold,
                    color = BirdsColors.mossDeep(dark),
                )
            }
        }
    }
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
                // Own-sticker URLs resolve to their 360px thumb; a
                // photo URL passes through unchanged (Glide
                // downsamples) and the full URL stays the error
                // fallback either way.
                model = OwnStickers.thumbUrl(url),
                errorModel = url,
                seed = url,
                placeholderRatio = if (size >= 90) 0.78f else 0.84f,
                showRetry = size >= 90,
                imagePadding = (size * 0.08).dp,
                contentDescription = null,
                modifier = Modifier.fillMaxSize(),
                contentScale = ContentScale.Fit,
            )
        } else {
            BirdPlaceholder(
                seed = "none",
                ratio = if (size >= 90) 0.78f else 0.84f,
                modifier = Modifier.fillMaxSize(),
            )
        }
    }
}

/** Raw sticker cutout, no container (iOS CutoutView). */
@Composable
fun CutoutImage(url: String?, height: Int, modifier: Modifier = Modifier) {
    val clipped = modifier.height(height.dp).clip(RoundedCornerShape(16.dp))
    if (url != null) {
        GlideImage(
            model = url,
            contentDescription = null,
            modifier = clipped,
            contentScale = ContentScale.Fit,
            seed = url,
            placeholderRatio = 0.70f,
            showRetry = true,
        )
    } else {
        BirdPlaceholder(seed = "none", ratio = 0.70f, modifier = clipped)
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
            CutoutImage(species.displayImageUrl, height = 78)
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

/** Seen badge for life-list species (iOS SpeciesListRow overlay):
 *  a white disc with a moss check, pinned to the thumbnail's
 *  bottom-trailing corner. */
@Composable
fun SeenBadge(modifier: Modifier = Modifier, discSize: Int = 15) {
    val dark = isSystemInDarkTheme()
    Box(
        modifier = modifier
            .size(discSize.dp)
            .background(Color.White, CircleShape),
        contentAlignment = Alignment.Center,
    ) {
        Icon(
            Icons.Filled.Check,
            contentDescription = null,
            tint = BirdsColors.moss(dark),
            modifier = Modifier.size((discSize * 0.68).dp),
        )
    }
}

/** List card with inline play (iOS SpeciesListRow). */
@Composable
fun SpeciesListRow(
    species: SpeciesSummary,
    isPlayingThis: Boolean,
    onPlayBest: (() -> Unit)?,
    seen: Boolean = false,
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
            Box {
                StickerView(species.displayImageUrl, size = 56)
                if (seen) {
                    SeenBadge(
                        Modifier
                            .align(Alignment.BottomEnd)
                            .offset(3.dp, 3.dp)
                    )
                }
            }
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
/** Discrete bar-height levels of the frame loop （泉 2026-11-21:
 *  bouncing-music-note style FRAME animation — heights snap between
 *  levels, one frame every 200ms, instead of morphing smoothly). */
private val SONO_LEVELS = floatArrayOf(1f, 0.55f, 0.8f, 0.35f, 0.65f, 0.45f)

/** One seeded bar of the native waveform, drawn identically by the
 *  static and animated variants below. */
private fun DrawScope.drawSonoBars(
    seedKey: Int,
    barCount: Int,
    tinted: Color,
    base: Color,
    progress: Float,
    frame: Int,
    animating: Boolean,
    brush: Brush? = null,
) {
    val slot = size.width / barCount
    var h = seedKey
    for (i in 0 until barCount) {
        h = h * 31 + i
        val frac = 0.25f + (kotlin.math.abs(h) % 70) / 100f
        // At rest the bars show the animation's initial frame
        // (frame 0), so pressing play never makes the strip jump
        // （泉 2026-11-21).
        val bounce = SONO_LEVELS[(frame + i) % SONO_LEVELS.size]
        val bh = size.height * frac * bounce
        val topLeft = Offset(i * slot + slot * 0.25f, (size.height - bh) / 2)
        val barSize = Size(slot * 0.5f, bh)
        val corner = CornerRadius(slot * 0.25f, slot * 0.25f)
        if (brush != null) {
            // Playing strip: brand gradient fill (青碧 -> 晨光琥珀),
            // phase-shifted by the caller so the amber band flows
            // across the bars. Heights/rhythm are untouched.
            drawRoundRect(brush = brush, topLeft = topLeft, size = barSize, cornerRadius = corner)
        } else {
            drawRoundRect(
                color = if (i.toFloat() / barCount <= progress) tinted else base,
                topLeft = topLeft,
                size = barSize,
                cornerRadius = corner,
            )
        }
    }
}

/** Native-drawn waveform bars — the unified sonogram stand-in (W10
 *  lineage, 泉 2026-11-21: code-drawn instead of an image file, so
 *  the playing state can bounce). Static variant. */
@Composable
fun SonoBars(
    seedKey: Int,
    barCount: Int,
    tinted: Color,
    base: Color,
    modifier: Modifier = Modifier,
    progress: Float = 0f,
) {
    Canvas(modifier = modifier) {
        drawSonoBars(seedKey, barCount, tinted, base, progress, 0, false)
    }
}

/** Frame-animated variant, shown while its recording is playing:
 *  a frame counter advances every 200ms and bar heights snap
 *  between SONO_LEVELS — no interpolation. When [gradientColors]
 *  is given (recording rows), the bars fill with that brand
 *  gradient and its phase flows across the strip; without it the
 *  tinted/base progress colors apply as before (full player). */
@Composable
fun AnimatedSonoBars(
    seedKey: Int,
    barCount: Int,
    tinted: Color,
    base: Color,
    modifier: Modifier = Modifier,
    progress: Float = 0f,
    gradientColors: List<Color>? = null,
) {
    var frame by remember { mutableIntStateOf(0) }
    LaunchedEffect(Unit) {
        while (true) {
            delay(200)
            frame = (frame + 1) % SONO_LEVELS.size
        }
    }
    // Gradient phase 0 -> 1 looping linearly; only composed when a
    // gradient is actually requested. The state is read inside the
    // draw lambda below, so phase ticks redraw without recomposing.
    val phaseState = if (gradientColors != null) {
        val transition = rememberInfiniteTransition(label = "sono-gradient")
        transition.animateFloat(
            initialValue = 0f, targetValue = 1f,
            animationSpec = infiniteRepeatable(
                tween(2400, easing = LinearEasing), RepeatMode.Restart),
            label = "sono-phase",
        )
    } else {
        null
    }
    Canvas(modifier = modifier) {
        val brush = gradientColors?.let { colors ->
            // A one-strip-wide gradient window sliding left -> right;
            // colors start and end on the same teal, so bars outside
            // the window clamp to teal and the amber band sweeps by.
            val shift = (phaseState?.value ?: 0f) * size.width * 2f
            Brush.linearGradient(
                colors = colors,
                start = Offset(-size.width + shift, 0f),
                end = Offset(shift, 0f),
            )
        }
        drawSonoBars(seedKey, barCount, tinted, base, progress, frame, true, brush)
    }
}

@Composable
fun CallRow(
    call: BirdCall,
    player: AudioPlayer,
    speciesName: String,
    onPlay: (BirdCall) -> Unit,
    onOpenPlayer: ((BirdCall) -> Unit)? = null,
) {
    val nowPlaying by player.nowPlaying.collectAsState()
    val isPlaying by player.isPlaying.collectAsState()
    val loadFailed by player.loadFailed.collectAsState()
    val isLoading by player.isLoading.collectAsState()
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
            // Waveform strip 96x30 with the amber progress line:
            // the native bars in every state （泉 2026-11-21) —
            // the frame animation's initial frame at rest, bouncing
            // while THIS row plays, no background, no sonogram
            // image anywhere in the app.
            val stripPlaying = isActive && isPlaying
            Box(
                modifier = Modifier
                    .width(96.dp)
                    .height(30.dp)
                    .clip(RoundedCornerShape(6.dp))
                    .background(Color.Transparent),
            ) {
                if (stripPlaying) {
                    AnimatedSonoBars(
                        seedKey = call.id.hashCode(), barCount = 20,
                        tinted = Color(0xFF74C69D), base = Color(0xFF74C69D),
                        modifier = Modifier.fillMaxSize().padding(horizontal = 6.dp),
                        // Playing: 青碧 -> 晨光琥珀 brand gradient
                        // flowing across the bars; rest stays the
                        // plain green frame below, unchanged.
                        gradientColors = listOf(
                            BirdsColors.moss(dark),
                            BirdsColors.PriBright,
                            BirdsColors.ochre(dark),
                            BirdsColors.moss(dark),
                        ),
                    )
                } else {
                    SonoBars(
                        seedKey = call.id.hashCode(), barCount = 20,
                        tinted = Color(0xFF74C69D), base = Color(0xFF74C69D),
                        modifier = Modifier.fillMaxSize().padding(horizontal = 6.dp),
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
                        if (call.source == "inaturalist") "iNaturalist" else null,
                    ).joinToString(" · "),
                    fontSize = 11.sp, color = BirdsColors.inkSub(dark),
                    maxLines = 1, overflow = TextOverflow.Ellipsis,
                )
                // Recording place + date on their own sub-line
                // （泉 2026-11-24), the stored strings shown as-is;
                // each part appears only when present, and there
                // is no line at all when the pack has neither.
                // (The country used to ride inside the meta line
                // above — it moved here so nothing prints twice.)
                val placeDate = listOfNotNull(
                    call.country?.takeIf { it.isNotBlank() },
                    call.recordedDate?.takeIf { it.isNotBlank() },
                ).joinToString(" · ")
                if (placeDate.isNotEmpty()) {
                    Text(
                        placeDate,
                        fontSize = 11.sp, color = BirdsColors.inkSub(dark),
                        maxLines = 1, overflow = TextOverflow.Ellipsis,
                    )
                }
            }
            Spacer(Modifier.width(4.dp))
            // 36dp circular play button on a 48dp touch target
            // （泉 2026-11-21: the bare 36dp button was hard to hit).
            // Micro-interactions: the icon spring-pops on every
            // play/pause toggle, and while playing a 青碧 -> 琥珀
            // gradient ring breathes around the button (composed
            // only while playing, so pause removes it at once).
            val playingThis = isActive && isPlaying
            val iconPop = rememberSpringPopScale(playingThis, peak = 1.35f)
            Box(
                modifier = Modifier
                    .size(48.dp)
                    .alpha(if (url == null) 0.35f else 1f)
                    .clip(CircleShape)
                    .clickable(enabled = url != null) { onPlay(call) },
                contentAlignment = Alignment.Center,
            ) {
                if (playingThis) {
                    val ringTransition =
                        rememberInfiniteTransition(label = "play-ring")
                    val ringScale by ringTransition.animateFloat(
                        initialValue = 0.94f, targetValue = 1.08f,
                        animationSpec = infiniteRepeatable(
                            tween(900, easing = FastOutSlowInEasing),
                            RepeatMode.Reverse),
                        label = "play-ring-scale",
                    )
                    val ringAlpha by ringTransition.animateFloat(
                        initialValue = 0.35f, targetValue = 0.9f,
                        animationSpec = infiniteRepeatable(
                            tween(900, easing = FastOutSlowInEasing),
                            RepeatMode.Reverse),
                        label = "play-ring-alpha",
                    )
                    Box(
                        modifier = Modifier
                            .size(42.dp)
                            .graphicsLayer {
                                scaleX = ringScale
                                scaleY = ringScale
                                alpha = ringAlpha
                            }
                            .border(
                                2.dp,
                                Brush.sweepGradient(
                                    listOf(
                                        BirdsColors.moss(dark),
                                        BirdsColors.ochre(dark),
                                        BirdsColors.moss(dark),
                                    )
                                ),
                                CircleShape,
                            ),
                    )
                }
                Box(
                    modifier = Modifier
                        .size(36.dp)
                        .background(
                            if (isActive) BirdsColors.moss(dark) else BirdsColors.card(dark),
                            CircleShape,
                        )
                        .then(
                            if (isActive) Modifier
                            else Modifier.border(1.5.dp, BirdsColors.moss(dark), CircleShape)
                        )
                        .clip(CircleShape),
                    contentAlignment = Alignment.Center,
                ) {
                    val tint = if (isActive) Color.White else BirdsColors.moss(dark)
                    when {
                        isActive && isLoading -> CircularProgressIndicator(
                            color = tint, modifier = Modifier.size(18.dp),
                            strokeWidth = 2.dp,
                        )
                        isActive && loadFailed -> Icon(
                            Icons.Filled.ErrorOutline, contentDescription = null,
                            tint = tint, modifier = Modifier.size(18.dp),
                        )
                        isActive && isPlaying -> Icon(
                            Icons.Filled.Pause, contentDescription = null,
                            tint = tint,
                            modifier = Modifier.size(18.dp).graphicsLayer {
                                scaleX = iconPop
                                scaleY = iconPop
                            },
                        )
                        else -> Icon(
                            Icons.Filled.PlayArrow, contentDescription = null,
                            tint = tint,
                            modifier = Modifier.size(18.dp).graphicsLayer {
                                scaleX = iconPop
                                scaleY = iconPop
                            },
                        )
                    }
                }
            }
            if (onOpenPlayer != null && url != null) {
                // 15dp glyph on a 44dp touch target.
                Box(
                    modifier = Modifier
                        .size(44.dp)
                        .clip(CircleShape)
                        .clickable { onOpenPlayer(call) },
                    contentAlignment = Alignment.Center,
                ) {
                    Icon(
                        Icons.Filled.OpenInFull, contentDescription = null,
                        tint = BirdsColors.inkSub(dark), modifier = Modifier.size(15.dp),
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
