package aiux.elements.theme

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.LocalTextStyle
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.ReadOnlyComposable
import androidx.compose.runtime.staticCompositionLocalOf
import aiux.elements.foundation.rememberReduceMotion

private val LocalAIEPalette = staticCompositionLocalOf<AIEPalette?> { null }
private val LocalAIEMotion = staticCompositionLocalOf { AIEMotionSettings.Default }

/**
 * Motion for collapsibles and everything built on them. Durations are milliseconds.
 * [None] turns collapsible motion off. The system "remove animations" setting also forces [None].
 */
@Immutable
data class AIEMotionSettings(
    val collapseOpen: Int = AIEMotion.collapseOpen,
    val collapseClose: Int = AIEMotion.collapseClose,
) {
    init {
        require(collapseOpen >= 0 && collapseClose >= 0) { "Motion durations cannot be negative." }
    }

    companion object {
        val Default: AIEMotionSettings = AIEMotionSettings()
        val None: AIEMotionSettings = AIEMotionSettings(collapseOpen = 0, collapseClose = 0)
    }
}

/** Reduced motion replaces any settings with [AIEMotionSettings.None]. */
internal fun aieResolveMotion(settings: AIEMotionSettings, reduceMotion: Boolean): AIEMotionSettings =
    if (reduceMotion) AIEMotionSettings.None else settings

/** Optional wrapper to re-theme. Without it, elements follow the system appearance. */
@Composable
fun AIETheme(
    darkTheme: Boolean = isSystemInDarkTheme(),
    light: AIEPalette = AIEPalette.Light,
    dark: AIEPalette = AIEPalette.Dark,
    motion: AIEMotionSettings = AIEMotionSettings.Default,
    fonts: AIEFonts = AIE.fonts,
    content: @Composable () -> Unit,
) {
    val palette = if (darkTheme) dark else light
    // Text with no style of its own follows the host's family too.
    val inherited = LocalTextStyle.current
    val textStyle = fonts.sans?.let { inherited.copy(fontFamily = it) } ?: inherited
    CompositionLocalProvider(
        LocalAIEPalette provides palette,
        LocalContentColor provides palette.foreground,
        LocalAIEMotion provides motion,
        LocalAIEFonts provides fonts,
        LocalTextStyle provides textStyle,
        content = content,
    )
}

object AIE {
    /** The active custom fonts; empty for the system fonts. */
    val fonts: AIEFonts
        @Composable @ReadOnlyComposable
        get() = LocalAIEFonts.current

    /** The active palette: `AIE.colors.mutedForeground`. */
    val colors: AIEPalette
        @Composable @ReadOnlyComposable
        get() = LocalAIEPalette.current
            ?: if (isSystemInDarkTheme()) AIEPalette.Dark else AIEPalette.Light

    /** The active motion, [AIEMotionSettings.None] under the system "remove animations" setting. */
    val motion: AIEMotionSettings
        @Composable
        get() = aieResolveMotion(LocalAIEMotion.current, rememberReduceMotion())
}
