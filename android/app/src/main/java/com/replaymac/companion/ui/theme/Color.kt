package com.replaymac.companion.ui.theme

import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color

/**
 * Semantic colours plus theme-reactive surface/label getters backed by [AppTheme.palette].
 * Canvas, card and accent come from [AppTheme.palette].
 */
object AppColors {
    val Danger = Color(0xFFFF453A)
    val DangerContainer = Color(0x29FF453A)

    val Success = Color(0xFF30D158)
    val SuccessContainer = Color(0x2930D158)

    val Warning = Color(0xFFFF9F0A)

    val SurfaceGlass: Color
        @Composable get() = AppTheme.palette.surfaceGlass

    val SurfaceGlassSubtle: Color
        @Composable get() = AppTheme.palette.surfaceGlassSubtle

    val GlassBorder: Color
        @Composable get() = AppTheme.palette.glassBorder

    val GlassBorderHighlight: Color
        @Composable get() = AppTheme.palette.glassBorderHighlight

    val Separator: Color
        @Composable get() = AppTheme.palette.separator

    val TextPrimary: Color
        @Composable get() = AppTheme.palette.textPrimary

    val TextSecondary: Color
        @Composable get() = AppTheme.palette.textSecondary

    val TextTertiary: Color
        @Composable get() = AppTheme.palette.textTertiary

    val IndicatorActive = Danger

    val IndicatorIdle: Color
        @Composable get() = AppTheme.palette.indicatorIdle
}

/** Corner radii shared with the desktop's AppTheme (8 / 12 / 18), scaled for touch. */
object AppRadii {
    const val Small = 10
    const val Medium = 14
    const val Large = 22
}
