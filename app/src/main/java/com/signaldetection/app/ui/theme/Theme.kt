package com.signaldetection.app.ui.theme

import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.graphics.Color

private val LightMaterialColors = lightColorScheme(
    primary = MintPrimary,
    onPrimary = Color.White,
    primaryContainer = MintPrimaryContainer,
    onPrimaryContainer = MintPrimaryDeep,
    secondary = SkySecondary,
    onSecondary = Color.White,
    secondaryContainer = SkySecondarySoft,
    onSecondaryContainer = Color(0xFF0369A1),
    background = LightCanvas,
    onBackground = LightTextPrimary,
    surface = LightCard,
    onSurface = LightTextPrimary,
    surfaceVariant = LightSubtleTile,
    onSurfaceVariant = LightTextSecondary,
    outline = LightBorder,
    outlineVariant = LightDivider
)

private val DarkMaterialColors = darkColorScheme(
    primary = DarkMintPrimary,
    onPrimary = Color(0xFF042F2E),
    primaryContainer = DarkMintContainer,
    onPrimaryContainer = Color(0xFF99F6E4),
    secondary = DarkSkySecondary,
    onSecondary = Color(0xFF082F49),
    secondaryContainer = DarkSkySoft,
    onSecondaryContainer = Color(0xFFBAE6FD),
    background = DarkCanvas,
    onBackground = DarkTextPrimary,
    surface = DarkCard,
    onSurface = DarkTextPrimary,
    surfaceVariant = DarkSubtleTile,
    onSurfaceVariant = DarkTextSecondary,
    outline = DarkBorder,
    outlineVariant = DarkDivider
)

@Composable
fun SignalClearTheme(
    darkTheme: Boolean = false,
    content: @Composable () -> Unit
) {
    val freshColors = if (darkTheme) DarkFreshColors else LightFreshColors
    val materialScheme = if (darkTheme) DarkMaterialColors else LightMaterialColors

    CompositionLocalProvider(LocalFreshColors provides freshColors) {
        MaterialTheme(
            colorScheme = materialScheme,
            typography = SignalTypography,
            content = content
        )
    }
}
