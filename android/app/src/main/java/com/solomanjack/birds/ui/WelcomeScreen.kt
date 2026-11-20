package com.solomanjack.birds.ui

import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.animation.core.Animatable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.solomanjack.birds.R

/** Deep-sky palette from the 2026-11-20 launch/welcome spec (the app
 *  icon's own gradient); fixed colors, same in light and dark mode. */
private val SkyTop = Color(0xFF009382)
private val SkyMid = Color(0xFF006571)
private val SkyDeep = Color(0xFF003F5E)
private val Amber = Color(0xFFF5A424)
private val WingTeal = Color(0xFF7FE7CF)
private val SkyBrush = Brush.verticalGradient(
    0f to SkyTop, 0.45f to SkyMid, 1f to SkyDeep,
)
private val AmberBrush = Brush.horizontalGradient(
    listOf(Color(0xFFFFC65C), Amber, Color(0xFFF08C1E)),
)
private val HeadlineAmberBrush = Brush.horizontalGradient(
    listOf(Color(0xFFFFB03A), Color(0xFFF58A1E)),
)

/**
 * First-launch welcome cover (spec 2026-11-20, deep variant): floating
 * cutout kingfisher, breathing sound bars, two-tone headline, pitch
 * line, three dark-glass stats, amber CTA. Shown once, after the
 * datapack is ready; 开始探索 / 跳过 both dismiss it for good.
 */
@Composable
fun WelcomeScreen(onDone: () -> Unit) {
    val entrance = remember { Animatable(0f) }
    LaunchedEffect(Unit) { entrance.animateTo(1f, tween(600)) }

    val transition = rememberInfiniteTransition(label = "welcome")
    val floatFrac by transition.animateFloat(
        initialValue = 0f, targetValue = 1f,
        animationSpec = infiniteRepeatable(tween(1900), RepeatMode.Reverse),
        label = "float",
    )
    val breathFrac by transition.animateFloat(
        initialValue = 0f, targetValue = 1f,
        animationSpec = infiniteRepeatable(tween(800), RepeatMode.Reverse),
        label = "breath",
    )

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(SkyBrush),
    ) {
        // Skip pill (top right)
        Box(
            modifier = Modifier
                .align(Alignment.TopEnd)
                .padding(top = 14.dp, end = 20.dp)
                .background(Color.White.copy(alpha = 0.16f), RoundedCornerShape(percent = 50))
                .clip(RoundedCornerShape(percent = 50))
                .clickable(onClick = onDone)
                .padding(horizontal = 14.dp, vertical = 6.dp),
        ) {
            Text(
                stringResource(R.string.skip),
                fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = Color.White,
            )
        }

        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(horizontal = 28.dp),
        ) {
            Spacer(Modifier.weight(1f))

            // Kingfisher: entrance from lower-right + fade, then float.
            Image(
                painter = painterResource(R.drawable.bird_cut),
                contentDescription = null,
                modifier = Modifier
                    .width(300.dp)
                    .align(Alignment.CenterHorizontally)
                    .alpha(entrance.value)
                    .offset(
                        x = (50 * (1f - entrance.value)).dp,
                        y = ((50 * (1f - entrance.value)) + (-14f + 28f * floatFrac)).dp,
                    ),
            )

            // Sound bars: amber / wing-teal alternating, breathing.
            Row(
                modifier = Modifier
                    .height(26.dp)
                    .align(Alignment.CenterHorizontally)
                    .padding(top = 6.dp),
                verticalAlignment = Alignment.Bottom,
                horizontalArrangement = Arrangement.spacedBy(5.dp),
            ) {
                val bases = listOf(10f, 18f, 26f, 14f, 21f)
                bases.forEachIndexed { i, base ->
                    val h = base * (0.45f + 0.55f * ((breathFrac + i * 0.17f) % 1f))
                    Box(
                        modifier = Modifier
                            .width(5.dp)
                            .height(h.dp)
                            .background(
                                if (i % 2 == 0) Amber else WingTeal,
                                RoundedCornerShape(3.dp),
                            ),
                    )
                }
            }

            Column(modifier = Modifier.padding(top = 22.dp)) {
                Text(
                    stringResource(R.string.welcome_title_1),
                    fontSize = 31.sp, fontWeight = FontWeight.ExtraBold, color = Color.White,
                )
                Text(
                    stringResource(R.string.welcome_title_2),
                    fontSize = 31.sp, fontWeight = FontWeight.ExtraBold,
                    style = TextStyle(brush = HeadlineAmberBrush),
                )
            }
            Text(
                stringResource(R.string.welcome_sub),
                fontSize = 13.sp, color = Color.White.copy(alpha = 0.68f),
                lineHeight = 19.sp,
                modifier = Modifier.padding(top = 12.dp),
            )

            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 20.dp),
                horizontalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                StatCard("11,011", stringResource(R.string.stat_guide), false, Modifier.weight(1f))
                StatCard(
                    stringResource(R.string.stat_recordings_value),
                    stringResource(R.string.stat_recordings), true, Modifier.weight(1f),
                )
                StatCard("11,011", stringResource(R.string.stat_stickers), false, Modifier.weight(1f))
            }

            Spacer(Modifier.weight(1f))

            // CTA
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(bottom = 30.dp)
                    .shadow(14.dp, RoundedCornerShape(percent = 50), ambientColor = Color(0x73F5A424), spotColor = Color(0x73F5A424))
                    .background(AmberBrush, RoundedCornerShape(percent = 50))
                    .clip(RoundedCornerShape(percent = 50))
                    .clickable(onClick = onDone)
                    .padding(vertical = 15.dp),
                contentAlignment = Alignment.Center,
            ) {
                Text(
                    stringResource(R.string.start_explore),
                    fontSize = 15.5.sp, fontWeight = FontWeight.Bold,
                    color = Color(0xFF16302B),
                )
            }
        }
    }
}

@Composable
private fun StatCard(value: String, label: String, amber: Boolean, modifier: Modifier = Modifier) {
    Column(
        modifier = modifier
            .background(Color.White.copy(alpha = 0.08f), RoundedCornerShape(16.dp))
            .border(1.dp, Color.White.copy(alpha = 0.14f), RoundedCornerShape(16.dp))
            .padding(vertical = 12.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Text(
            value,
            fontSize = 17.sp, fontWeight = FontWeight.Bold,
            color = if (amber) Amber else Color.White,
        )
        Spacer(Modifier.height(3.dp))
        Text(label, fontSize = 10.5.sp, color = Color.White.copy(alpha = 0.55f))
    }
}
