package com.solomanjack.birds.theme

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color

/**
 * 晨雾青谷 design tokens — the same scheme as the iOS app (picked by 泉
 * 2026-11-19): mist-teal primary, morning amber accent, glass cards over a
 * pale mint gradient. Keep these values in sync with iOS Theme.swift.
 */
object BirdsColors {
    val Ink = Color(0xFF16302B)
    val Sub = Color(0xFF64837A)
    val Primary = Color(0xFF0E9F8F)
    val PrimaryDeep = Color(0xFF0B7E72)
    val GradientBright = Color(0xFF1CC7A8)
    val Amber = Color(0xFFF5A524)
    val Glass = Color(0xADFFFFFF)            // white 68%
    val GlassBorder = Color(0xFFFFFFFF)
    val Shadow = Color(0x1A0E6E64)           // rgba(14,110,100,.10)
    val BgTop = Color(0xFFEFF8F5)
    val BgBottom = Color(0xFFF9FBFA)
    val Favorite = Color(0xFFF07B5C)
    val PlayerWell = Color(0xFF16211E)
    val LcGreen = Color(0xFF2E8B57)

    val InkDark = Color(0xFFE4F0EB)
    val SubDark = Color(0xFF8FAFA3)
    val GlassDark = Color(0xAD16241F)
    val BgTopDark = Color(0xFF0C1512)
    val BgBottomDark = Color(0xFF101B17)

    fun pageBrush(dark: Boolean): Brush = Brush.verticalGradient(
        colors = if (dark) listOf(BgTopDark, BgBottomDark) else listOf(BgTop, BgBottom)
    )
    val heroBrush: Brush = Brush.linearGradient(
        colors = listOf(GradientBright, Primary, PrimaryDeep)
    )
}

private val LightScheme = lightColorScheme(
    primary = BirdsColors.Primary,
    onPrimary = Color.White,
    secondary = BirdsColors.Amber,
    background = BirdsColors.BgBottom,
    surface = Color.White,
    onBackground = BirdsColors.Ink,
    onSurface = BirdsColors.Ink,
)

private val DarkScheme = darkColorScheme(
    primary = BirdsColors.GradientBright,
    onPrimary = Color(0xFF06281F),
    secondary = BirdsColors.Amber,
    background = BirdsColors.BgBottomDark,
    surface = BirdsColors.GlassDark,
    onBackground = BirdsColors.InkDark,
    onSurface = BirdsColors.InkDark,
)

@Composable
fun BirdsTheme(
    darkTheme: Boolean = isSystemInDarkTheme(),
    content: @Composable () -> Unit
) {
    MaterialTheme(
        colorScheme = if (darkTheme) DarkScheme else LightScheme,
        content = content
    )
}
