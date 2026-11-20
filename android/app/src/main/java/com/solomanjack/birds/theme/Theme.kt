package com.solomanjack.birds.theme

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color

/**
 * 晨雾青谷 design tokens — ported 1:1 from the iOS Theme.swift (方案 A,
 * picked by 泉 2026-11-19). Every value below names its iOS counterpart;
 * keep the two files in sync. Dark mode is the 夜巡 adaptation.
 */
object BirdsColors {
    // Brand — 青碧
    val Moss = Color(0xFF0E9F8F)              // primary teal (dark: #35CDB6)
    val MossDark = Color(0xFF35CDB6)
    val MossDeep = Color(0xFF0B7E72)          // pressed / deep teal (dark: #0E9F8F)
    val MossDeepDark = Color(0xFF0E9F8F)
    val PriBright = Color(0xFF1CC7A8)
    val MossTint = Color(0xFFDFF2EE)          // pale teal fill (dark: #14332C)
    val MossTintDark = Color(0xFF14332C)
    val Ochre = Color(0xFFF5A524)             // 晨光琥珀 (dark: #F7B955)
    val OchreDark = Color(0xFFF7B955)

    // Surfaces
    val PaperTop = Color(0xFFEFF8F5)          // dark: #0D1713
    val PaperTopDark = Color(0xFF0D1713)
    val PaperBottom = Color(0xFFF9FBFA)       // dark: #0A100E
    val PaperBottomDark = Color(0xFF0A100E)
    val Card = Color(0xFFFFFFFF)              // solid card surface (dark: #16211C)
    val CardDark = Color(0xFF16211C)
    val GlassFill = Color(0xADFFFFFF)         // white 68% (dark: white 8%)
    val GlassFillDark = Color(0x14FFFFFF)
    val GlassBorder = Color(0xE6FFFFFF)       // white 90% (dark: white 14%)
    val GlassBorderDark = Color(0x24FFFFFF)
    val GlassShadow = Color(0x1A0E6E64)       // rgba(14,110,100,.10)

    // Text
    val Ink = Color(0xFF16302B)               // dark: #EAF4F0
    val InkDark = Color(0xFFEAF4F0)
    val InkSub = Color(0xFF64837A)            // dark: #8FAFA6
    val InkSubDark = Color(0xFF8FAFA6)
    val Hairline = Color(0xFFE3EFEA)          // dark: #22332C
    val HairlineDark = Color(0xFF22332C)
    val StickerBack = Color(0xFFFFFFFF)       // dark: #1E2B26
    val StickerBackDark = Color(0xFF1E2B26)
    val SideRail = Color(0xFFEAF4EF)          // guide order rail (dark: #101B17)
    val SideRailDark = Color(0xFF101B17)

    // Semantic
    val Warn = Color(0xFFE9A23B)
    val Danger = Color(0xFFD64545)
    val Heart = Color(0xFFF07B5C)
    val PlayerWell = Color(0xFF16211E)

    fun moss(dark: Boolean) = if (dark) MossDark else Moss
    fun mossDeep(dark: Boolean) = if (dark) MossDeepDark else MossDeep
    fun mossTint(dark: Boolean) = if (dark) MossTintDark else MossTint
    fun ochre(dark: Boolean) = if (dark) OchreDark else Ochre
    fun ink(dark: Boolean) = if (dark) InkDark else Ink
    fun inkSub(dark: Boolean) = if (dark) InkSubDark else InkSub
    fun card(dark: Boolean) = if (dark) CardDark else Card
    fun glassFill(dark: Boolean) = if (dark) GlassFillDark else GlassFill
    fun glassBorder(dark: Boolean) = if (dark) GlassBorderDark else GlassBorder
    fun hairline(dark: Boolean) = if (dark) HairlineDark else Hairline
    fun stickerBack(dark: Boolean) = if (dark) StickerBackDark else StickerBack
    fun sideRail(dark: Boolean) = if (dark) SideRailDark else SideRail
    fun paperTop(dark: Boolean) = if (dark) PaperTopDark else PaperTop

    fun pageBrush(dark: Boolean): Brush = Brush.verticalGradient(
        colors = if (dark) listOf(PaperTopDark, PaperBottomDark) else listOf(PaperTop, PaperBottom)
    )

    /** iOS LinearGradient.todayCard: #0FA898 -> #1CC7A8, diagonal. */
    val todayBrush: Brush = Brush.linearGradient(
        colors = listOf(Color(0xFF0FA898), Color(0xFF1CC7A8))
    )

    /** iOS LinearGradient.cta: #11B3A1 -> #0B8C7D, horizontal. */
    val ctaBrush: Brush = Brush.horizontalGradient(
        colors = listOf(Color(0xFF11B3A1), Color(0xFF0B8C7D))
    )

    /** IUCN badge color (fixed semantics, same in both schemes). */
    fun iucn(code: String?): Color = when (code?.uppercase()) {
        "LC" -> Color(0xFF2E8B57)
        "NT" -> Color(0xFFD9A62E)
        "VU" -> Color(0xFFF08C2E)
        "EN" -> Color(0xFFE76F51)
        "CR" -> Color(0xFFD64545)
        "EW", "EX" -> Color(0xFF5C5A55)
        else -> Color(0xFF9A9C97)
    }

    /** Recording quality color: A teal-green -> E gray. */
    fun quality(q: String?, dark: Boolean): Color = when (q?.uppercase()) {
        "A" -> moss(dark)
        "B" -> if (dark) Color(0xFF8FBC8F) else Color(0xFF74A57F)
        "C" -> if (dark) Color(0xFFF4C453) else Color(0xFFE9A23B)
        "D" -> if (dark) Color(0xFFF4A261) else Color(0xFFE76F51)
        else -> if (dark) Color(0xFF6B6862) else Color(0xFF9A9C97)
    }
}

private val LightScheme = lightColorScheme(
    primary = BirdsColors.Moss,
    onPrimary = Color.White,
    secondary = BirdsColors.Ochre,
    background = BirdsColors.PaperBottom,
    surface = Color.White,
    onBackground = BirdsColors.Ink,
    onSurface = BirdsColors.Ink,
)

private val DarkScheme = darkColorScheme(
    primary = BirdsColors.MossDark,
    onPrimary = Color(0xFF06281F),
    secondary = BirdsColors.OchreDark,
    background = BirdsColors.PaperBottomDark,
    surface = BirdsColors.CardDark,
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
