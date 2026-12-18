package com.signaldetection.app.ui.theme

import androidx.compose.runtime.Immutable
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Color
import com.signaldetection.app.data.model.GnssConstellation
import com.signaldetection.app.data.model.SignalQuality

// Fresh Light Palette ("晴空薄荷")
val MintPrimary = Color(0xFF0D9488)
val MintPrimaryDeep = Color(0xFF0F766E)
val MintPrimaryContainer = Color(0xFFCCFBF1)
val MintPrimarySoft = Color(0xFFEAF8F6)
val SkySecondary = Color(0xFF0284C7)
val SkySecondarySoft = Color(0xFFE0F2FE)

val LightCanvas = Color(0xFFF3F8F7)
val LightCard = Color(0xFFFFFFFF)
val LightSubtleTile = Color(0xFFF6FAFA)
val LightBorder = Color(0xFFDCEBE8)
val LightDivider = Color(0xFFEAF2F0)
val LightTextPrimary = Color(0xFF0F292A)
val LightTextSecondary = Color(0xFF4C6A6D)
val LightTextMuted = Color(0xFF7D9A9C)

// Deep Mint Dark Palette ("静谧深青")
val DarkMintPrimary = Color(0xFF2DD4BF)
val DarkMintContainer = Color(0xFF134E4A)
val DarkMintSoft = Color(0xFF122F30)
val DarkSkySecondary = Color(0xFF38BDF8)
val DarkSkySoft = Color(0xFF0F2E42)

val DarkCanvas = Color(0xFF0B1517)
val DarkCard = Color(0xFF122124)
val DarkSubtleTile = Color(0xFF172A2E)
val DarkBorder = Color(0xFF20383D)
val DarkDivider = Color(0xFF1B3035)
val DarkTextPrimary = Color(0xFFEAF6F5)
val DarkTextSecondary = Color(0xFF97B5B8)
val DarkTextMuted = Color(0xFF668487)

// Signal Quality Semantic Colors
val SignalExcellentLight = Color(0xFF059669)
val SignalExcellentBgLight = Color(0xFFECFDF5)
val SignalGoodLight = Color(0xFF0D9488)
val SignalGoodBgLight = Color(0xFFF0FDFA)
val SignalFairLight = Color(0xFFD97706)
val SignalFairBgLight = Color(0xFFFFFBEB)
val SignalPoorLight = Color(0xFFE11D48)
val SignalPoorBgLight = Color(0xFFFFF1F2)

val SignalExcellentDark = Color(0xFF34D399)
val SignalExcellentBgDark = Color(0xFF0E2F26)
val SignalGoodDark = Color(0xFF2DD4BF)
val SignalGoodBgDark = Color(0xFF103130)
val SignalFairDark = Color(0xFFFBBF24)
val SignalFairBgDark = Color(0xFF332710)
val SignalPoorDark = Color(0xFFFB7185)
val SignalPoorBgDark = Color(0xFF381620)

// WiFi Channel Curve Palette (fresh, distinct, readable)
val ChannelPalette = listOf(
    Color(0xFF0D9488), // Mint Teal
    Color(0xFF0284C7), // Sky Blue
    Color(0xFF10B981), // Emerald
    Color(0xFFF59E0B), // Warm Amber
    Color(0xFF8B5CF6), // Soft Violet
    Color(0xFFF43F5E), // Fresh Coral
    Color(0xFF06B6D4), // Cyan
    Color(0xFFEC4899)  // Rose
)

@Immutable
data class FreshColors(
    val isDark: Boolean,
    val canvas: Color,
    val card: Color,
    val subtleTile: Color,
    val border: Color,
    val divider: Color,
    val primary: Color,
    val primarySoft: Color,
    val primaryContainer: Color,
    val secondary: Color,
    val secondarySoft: Color,
    val textPrimary: Color,
    val textSecondary: Color,
    val textMuted: Color,
    val excellent: Color,
    val excellentBg: Color,
    val good: Color,
    val goodBg: Color,
    val fair: Color,
    val fairBg: Color,
    val poor: Color,
    val poorBg: Color
) {
    fun qualityFg(q: SignalQuality): Color = when (q) {
        SignalQuality.EXCELLENT -> excellent
        SignalQuality.GOOD -> good
        SignalQuality.FAIR -> fair
        SignalQuality.POOR -> poor
        SignalQuality.UNKNOWN -> textMuted
    }

    fun qualityBg(q: SignalQuality): Color = when (q) {
        SignalQuality.EXCELLENT -> excellentBg
        SignalQuality.GOOD -> goodBg
        SignalQuality.FAIR -> fairBg
        SignalQuality.POOR -> poorBg
        SignalQuality.UNKNOWN -> subtleTile
    }

    fun constellationColor(c: GnssConstellation): Color = when (c) {
        GnssConstellation.GPS -> if (isDark) Color(0xFF38BDF8) else Color(0xFF0284C7)
        GnssConstellation.BEIDOU -> if (isDark) Color(0xFFFB7185) else Color(0xFFE11D48)
        GnssConstellation.GLONASS -> if (isDark) Color(0xFFA78BFA) else Color(0xFF7C3AED)
        GnssConstellation.GALILEO -> if (isDark) Color(0xFF2DD4BF) else Color(0xFF0D9488)
        GnssConstellation.QZSS -> if (isDark) Color(0xFFFBBF24) else Color(0xFFD97706)
        GnssConstellation.SBAS,
        GnssConstellation.IRNSS,
        GnssConstellation.UNKNOWN -> textMuted
    }
}

val LightFreshColors = FreshColors(
    isDark = false,
    canvas = LightCanvas,
    card = LightCard,
    subtleTile = LightSubtleTile,
    border = LightBorder,
    divider = LightDivider,
    primary = MintPrimary,
    primarySoft = MintPrimarySoft,
    primaryContainer = MintPrimaryContainer,
    secondary = SkySecondary,
    secondarySoft = SkySecondarySoft,
    textPrimary = LightTextPrimary,
    textSecondary = LightTextSecondary,
    textMuted = LightTextMuted,
    excellent = SignalExcellentLight,
    excellentBg = SignalExcellentBgLight,
    good = SignalGoodLight,
    goodBg = SignalGoodBgLight,
    fair = SignalFairLight,
    fairBg = SignalFairBgLight,
    poor = SignalPoorLight,
    poorBg = SignalPoorBgLight
)

val DarkFreshColors = FreshColors(
    isDark = true,
    canvas = DarkCanvas,
    card = DarkCard,
    subtleTile = DarkSubtleTile,
    border = DarkBorder,
    divider = DarkDivider,
    primary = DarkMintPrimary,
    primarySoft = DarkMintSoft,
    primaryContainer = DarkMintContainer,
    secondary = DarkSkySecondary,
    secondarySoft = DarkSkySoft,
    textPrimary = DarkTextPrimary,
    textSecondary = DarkTextSecondary,
    textMuted = DarkTextMuted,
    excellent = SignalExcellentDark,
    excellentBg = SignalExcellentBgDark,
    good = SignalGoodDark,
    goodBg = SignalGoodBgDark,
    fair = SignalFairDark,
    fairBg = SignalFairBgDark,
    poor = SignalPoorDark,
    poorBg = SignalPoorBgDark
)

val LocalFreshColors = staticCompositionLocalOf { LightFreshColors }
