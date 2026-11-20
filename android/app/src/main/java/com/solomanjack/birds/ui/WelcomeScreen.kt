package com.solomanjack.birds.ui

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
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
private val SkyBrush = Brush.verticalGradient(
    0f to SkyTop, 0.45f to SkyMid, 1f to SkyDeep,
)
private val AmberBrush = Brush.horizontalGradient(
    listOf(Color(0xFFFFC65C), Amber, Color(0xFFF08C1E)),
)

/**
 * First-launch welcome screen. Since 2026-11-20 evening （泉） it uses
 * the SAME 主推 static composition as the launch screen: cutout
 * kingfisher centered high, ALCEDO wordmark, subtitle, amber bar,
 * localized footer line; the amber CTA / skip pill dismiss it for
 * good. The wordmark lines are brand text (never localized); the
 * footer goes through resources (27 languages).
 */
@Composable
fun WelcomeScreen(onDone: () -> Unit) {
    val entrance = remember { Animatable(0f) }
    LaunchedEffect(Unit) { entrance.animateTo(1f, tween(600)) }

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
                .padding(horizontal = 28.dp)
                .alpha(entrance.value),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Spacer(Modifier.weight(1f))

            Image(
                painter = painterResource(R.drawable.bird_cut),
                contentDescription = null,
                modifier = Modifier.width(272.dp),
            )

            Text(
                "ALCEDO",
                fontSize = 34.sp, fontWeight = FontWeight.Bold, color = Color.White,
                style = TextStyle(letterSpacing = 7.sp),
                modifier = Modifier.padding(top = 26.dp),
            )
            Text(
                "BIRD SOUND ID & FIELD GUIDE",
                fontSize = 11.sp, color = Color.White.copy(alpha = 0.55f),
                style = TextStyle(letterSpacing = 2.2.sp),
                modifier = Modifier.padding(top = 7.dp),
            )
            Box(
                modifier = Modifier
                    .padding(top = 14.dp)
                    .width(36.dp)
                    .height(4.dp)
                    .background(Amber, RoundedCornerShape(2.dp)),
            )
            Text(
                stringResource(R.string.welcome_footer),
                fontSize = 11.sp, color = Color.White.copy(alpha = 0.5f),
                modifier = Modifier.padding(top = 14.dp),
            )

            Spacer(Modifier.weight(2f))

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
