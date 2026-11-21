package com.solomanjack.birds.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.calculatePan
import androidx.compose.foundation.gestures.calculateZoom
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Close
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import com.solomanjack.birds.R
import com.solomanjack.birds.data.BirdPhoto

/**
 * Full-screen photo viewer （泉 2026-11-20): the gallery slides
 * (real photos first, the sticker last) at full size; swipe to
 * switch, pinch or double-tap to zoom, drag to pan while zoomed.
 * One shared zoom state, reset on every page change, and the
 * pager locks while zoomed so pans never fight page swipes.
 */
@Composable
fun PhotoViewerDialog(
    photos: List<BirdPhoto>,
    stickerUrl: String,
    startIndex: Int,
    onClose: () -> Unit,
) {
    val slideCount = photos.size + 1
    Dialog(
        onDismissRequest = onClose,
        properties = DialogProperties(
            usePlatformDefaultWidth = false,
            decorFitsSystemWindows = false,
        ),
    ) {
        val pagerState = rememberPagerState(
            initialPage = startIndex.coerceIn(0, slideCount - 1),
        ) { slideCount }
        var scale by remember { mutableFloatStateOf(1f) }
        var offset by remember { mutableStateOf(Offset.Zero) }
        LaunchedEffect(pagerState.currentPage) {
            scale = 1f
            offset = Offset.Zero
        }
        Box(
            Modifier
                .fillMaxSize()
                .background(Color.Black),
        ) {
            HorizontalPager(
                state = pagerState,
                userScrollEnabled = scale <= 1.01f,
                modifier = Modifier.fillMaxSize(),
            ) { page ->
                if (page < photos.size) {
                    Box(
                        Modifier
                            .fillMaxSize()
                            // NOT detectTransformGestures: it consumes
                            // single-finger drags even at scale 1, which
                            // starved the pager — the viewer was stuck
                            // on the first photo （泉 2026-11-21). This
                            // loop only consumes (and transforms) when
                            // a pinch is on screen or the page is
                            // already zoomed; a plain one-finger swipe
                            // at scale 1 passes through to the pager.
                            .pointerInput(page) {
                                awaitEachGesture {
                                    awaitFirstDown(requireUnconsumed = false)
                                    var event = awaitPointerEvent()
                                    while (event.changes.any { it.pressed }) {
                                        val twoPointers =
                                            event.changes.count { it.pressed } >= 2
                                        if (scale > 1.01f || twoPointers) {
                                            val next = (scale * event.calculateZoom())
                                                .coerceIn(1f, 5f)
                                            scale = next
                                            offset = if (next > 1.01f) {
                                                offset + event.calculatePan()
                                            } else {
                                                Offset.Zero
                                            }
                                            event.changes.forEach {
                                                if (it.positionChanged()) it.consume()
                                            }
                                        }
                                        event = awaitPointerEvent()
                                    }
                                }
                            }
                            .pointerInput(page) {
                                detectTapGestures(
                                    onDoubleTap = {
                                        if (scale > 1.01f) {
                                            scale = 1f
                                            offset = Offset.Zero
                                        } else {
                                            scale = 2.5f
                                        }
                                    },
                                )
                            },
                        contentAlignment = Alignment.Center,
                    ) {
                        GlideImage(
                            model = photos[page].url,
                            contentDescription = null,
                            modifier = Modifier
                                .fillMaxSize()
                                .graphicsLayer(
                                    scaleX = scale, scaleY = scale,
                                    translationX = offset.x,
                                    translationY = offset.y,
                                ),
                            contentScale = ContentScale.Fit,
                            seed = photos[page].url,
                            placeholderRatio = 0.70f,
                        )
                    }
                } else {
                    // Sticker slide: transparent cutout on the
                    // app's pale page tint, not on black.
                    Box(
                        Modifier
                            .fillMaxSize()
                            .background(Color(0xFFEFF8F5)),
                        contentAlignment = Alignment.Center,
                    ) {
                        CutoutImage(stickerUrl, height = 420)
                    }
                }
            }
            IconButton(
                onClick = onClose,
                modifier = Modifier
                    .align(Alignment.TopStart)
                    .padding(14.dp)
                    .background(Color.Black.copy(alpha = 0.45f), CircleShape),
            ) {
                Icon(
                    Icons.Filled.Close, contentDescription = null,
                    tint = Color.White,
                )
            }
            Text(
                "${pagerState.currentPage + 1} / $slideCount",
                fontSize = 12.sp, fontWeight = FontWeight.Bold,
                color = Color.White,
                modifier = Modifier
                    .align(Alignment.TopEnd)
                    .padding(14.dp)
                    .background(
                        Color.Black.copy(alpha = 0.45f),
                        RoundedCornerShape(percent = 50),
                    )
                    .padding(horizontal = 10.dp, vertical = 4.dp),
            )
            val cur = pagerState.currentPage
            if (cur < photos.size) {
                val parts = photos[cur].creditParts
                if (parts.isNotEmpty()) {
                    Text(
                        "${stringResource(R.string.photo)} \u00B7 $parts",
                        fontSize = 10.5.sp, color = Color.White.copy(alpha = 0.85f),
                        maxLines = 1,
                        modifier = Modifier
                            .align(Alignment.BottomCenter)
                            .padding(16.dp)
                            .background(
                                Color.Black.copy(alpha = 0.45f),
                                RoundedCornerShape(percent = 50),
                            )
                            .padding(horizontal = 10.dp, vertical = 4.dp),
                    )
                }
            }
        }
    }
}
