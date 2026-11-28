package aiux.elements.theme

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.LocalContentColor
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.ReadOnlyComposable
import androidx.compose.runtime.staticCompositionLocalOf

private val LocalAIEPalette = staticCompositionLocalOf<AIEPalette?> { null }

/** Optional wrapper to re-theme. Without it, elements follow the system appearance. */
@Composable
fun AIETheme(
    darkTheme: Boolean = isSystemInDarkTheme(),
    light: AIEPalette = AIEPalette.Light,
    dark: AIEPalette = AIEPalette.Dark,
    content: @Composable () -> Unit,
) {
    val palette = if (darkTheme) dark else light
    CompositionLocalProvider(
        LocalAIEPalette provides palette,
        LocalContentColor provides palette.foreground,
        content = content,
    )
}

object AIE {
    /** The active palette: `AIE.colors.mutedForeground`. */
    val colors: AIEPalette
        @Composable @ReadOnlyComposable
        get() = LocalAIEPalette.current
            ?: if (isSystemInDarkTheme()) AIEPalette.Dark else AIEPalette.Light
}
