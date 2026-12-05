package aiux.compose

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import aiux.elements.theme.AIEFonts
import aiux.elements.theme.AIEMotionSettings
import aiux.elements.theme.AIEPalette
import aiux.elements.theme.AIETheme

/**
 * AIUX theme contract (plan §7) mapped onto Material3 primitives.
 *
 * Apps supply role values; the renderer translates them to platform
 * primitives. Dark/light ship from day one via [AIUXThemeProvider].
 * Font sizes use `sp`, so system large-font accessibility scaling applies
 * automatically; layout honors [AIUXDensity].
 */

@Immutable
data class AIUXColors(
    val background: Color,
    val surface: Color,
    val surfaceElevated: Color,
    val userSurface: Color,
    val assistantSurface: Color,
    val accent: Color,
    val accentForeground: Color,
    val muted: Color,
    val mutedForeground: Color,
    val border: Color,
    val destructive: Color,
    val destructiveForeground: Color,
    val success: Color,
    val warning: Color,
    val foreground: Color,
    // Code blocks render as ChatGPT-style dark cards in both themes.
    val codeSurface: Color = Color(0xFF171717),
    val codeForeground: Color = Color(0xFFECECEC),
    // Composer/input field surface — darker than elevated cards in dark mode.
    val inputSurface: Color = surfaceElevated,
)

@Immutable
data class AIUXTypography(
    val body: TextStyle,
    val caption: TextStyle,
    val label: TextStyle,
    val heading: TextStyle,
    val title: TextStyle,
    val code: TextStyle,
)

@Immutable
data class AIUXSpacing(
    val xs: Dp = 4.dp,
    val sm: Dp = 8.dp,
    val md: Dp = 12.dp,
    val lg: Dp = 16.dp,
    val xl: Dp = 24.dp,
) {
    fun gap(name: String?): Dp = when (name) {
        "xs" -> xs; "sm" -> sm; "md" -> md; "lg" -> lg; "xl" -> xl; else -> md
    }
    fun padding(name: String?): Dp = when (name) {
        "none" -> 0.dp; "xs" -> xs; "sm" -> sm; "md" -> md; "lg" -> lg; else -> md
    }
}

@Immutable
data class AIUXRadii(
    val sm: Dp = 8.dp,
    val md: Dp = 12.dp,
    val lg: Dp = 20.dp,
) {
    fun radius(name: String?): Dp = when (name) {
        "sm" -> sm; "md" -> md; "lg" -> lg; "full" -> 999.dp; else -> md
    }
}

enum class AIUXMotion { Full, Reduced }

enum class AIUXDensityMode { Compact, Comfortable }

@Immutable
data class AIUXTheme(
    val colors: AIUXColors,
    val typography: AIUXTypography,
    val spacing: AIUXSpacing = AIUXSpacing(),
    val radii: AIUXRadii = AIUXRadii(),
    val motion: AIUXMotion = AIUXMotion.Full,
    val density: AIUXDensityMode = AIUXDensityMode.Comfortable,
    /** Custom fonts for the elements; set with [withFonts] so the type roles follow. */
    val fonts: AIEFonts = AIEFonts(),
) {
    /** This theme in the host's fonts. A missing family keeps the current one. */
    fun withFonts(fonts: AIEFonts): AIUXTheme {
        fun TextStyle.inFamily(family: FontFamily?) = if (family == null) this else copy(fontFamily = family)
        val heading = fonts.heading ?: fonts.sans
        return copy(
            fonts = fonts,
            typography = typography.copy(
                body = typography.body.inFamily(fonts.sans),
                caption = typography.caption.inFamily(fonts.sans),
                label = typography.label.inFamily(fonts.sans),
                heading = typography.heading.inFamily(heading),
                title = typography.title.inFamily(heading),
                code = typography.code.inFamily(fonts.mono),
            ),
        )
    }

    companion object {
        private val m3Light = lightColorScheme()
        private val m3Dark = darkColorScheme()

        /**
         * Default palettes follow the ChatGPT mobile design language: white /
         * near-black surfaces, gray user bubbles, flat (unbubbled) assistant
         * messages, and a monochrome accent for send/approve actions.
         */
        fun light(): AIUXTheme = AIUXTheme(
            colors = AIUXColors(
                background = Color(0xFFFFFFFF),
                surface = Color(0xFFFFFFFF),
                surfaceElevated = Color(0xFFF4F4F5),
                userSurface = Color(0xFFECECF1),
                assistantSurface = Color.Transparent,
                accent = Color(0xFF0D0D0D),
                accentForeground = Color(0xFFFFFFFF),
                muted = Color(0xFFF4F4F5),
                mutedForeground = Color(0xFF707070),
                border = Color(0xFFE6E6E6),
                destructive = Color(0xFFD92D20),
                destructiveForeground = Color(0xFFFFFFFF),
                success = Color(0xFF2E7D32),
                warning = Color(0xFFF9A825),
                foreground = Color(0xFF0D0D0D),
                inputSurface = Color(0xFFFFFFFF),
            ),
            typography = defaultTypography(),
        )

        fun dark(): AIUXTheme = AIUXTheme(
            colors = AIUXColors(
                background = Color(0xFF0C0C0C),
                surface = Color(0xFF0C0C0C),
                surfaceElevated = Color(0xFF242424),
                userSurface = Color(0xFF2F2F2F),
                assistantSurface = Color.Transparent,
                accent = Color(0xFFFFFFFF),
                accentForeground = Color(0xFF0D0D0D),
                muted = Color(0xFF2A2A2A),
                mutedForeground = Color(0xFFB4B4B4),
                border = Color(0xFF333333),
                destructive = Color(0xFFF97066),
                destructiveForeground = Color(0xFF0D0D0D),
                success = Color(0xFF81C784),
                warning = Color(0xFFFFD54F),
                foreground = Color(0xFFECECEC),
                inputSurface = Color(0xFF1F1F1F),
            ),
            typography = defaultTypography(),
        )

        private fun defaultTypography() = AIUXTypography(
            body = TextStyle(fontSize = 16.sp, lineHeight = 24.sp),
            caption = TextStyle(fontSize = 12.sp, lineHeight = 16.sp),
            label = TextStyle(fontSize = 14.sp, lineHeight = 20.sp),
            heading = TextStyle(fontSize = 20.sp, lineHeight = 26.sp),
            title = TextStyle(fontSize = 17.sp, lineHeight = 23.sp),
            code = TextStyle(fontFamily = FontFamily.Monospace, fontSize = 13.sp, lineHeight = 19.sp),
        )

        /** Map role defaults from a Material3 color scheme (plan §7 roles). */
        fun fromM3(c: androidx.compose.material3.ColorScheme): AIUXTheme = AIUXTheme(
            colors = AIUXColors(
                background = c.background,
                surface = c.surface,
                surfaceElevated = c.surfaceContainerHigh,
                userSurface = c.primaryContainer,
                assistantSurface = c.surfaceContainerHigh,
                accent = c.primary,
                accentForeground = c.onPrimary,
                muted = c.surfaceVariant,
                mutedForeground = c.onSurfaceVariant,
                border = c.outlineVariant,
                destructive = c.error,
                destructiveForeground = c.onError,
                success = Color(0xFF2E7D32).takeIf { c == m3Light } ?: Color(0xFF81C784),
                warning = Color(0xFFF9A825).takeIf { c == m3Light } ?: Color(0xFFFFD54F),
                foreground = c.onSurface,
                codeSurface = c.inverseSurface,
                codeForeground = c.inverseOnSurface,
                inputSurface = c.surfaceContainer,
            ),
            typography = defaultTypography(),
        )
    }
}

val LocalAIUXTheme = staticCompositionLocalOf { AIUXTheme.light() }

object AIUX {
    val theme: AIUXTheme
        @Composable get() = LocalAIUXTheme.current
}

/**
 * Installs the AIUX theme. Wraps content in [MaterialTheme] mapped from the
 * role colors so stock M3 components inside AI surfaces stay consistent.
 */
@Composable
fun AIUXThemeProvider(
    theme: AIUXTheme = if (isSystemInDarkTheme()) AIUXTheme.dark() else AIUXTheme.light(),
    content: @Composable () -> Unit,
) {
    val c = theme.colors
    val scheme = if (c.background.luminance() < 0.5f) darkColorScheme() else lightColorScheme()
    MaterialTheme(
        colorScheme = scheme.copy(
            background = c.background,
            surface = c.surface,
            surfaceContainerHigh = c.surfaceElevated,
            primary = c.accent,
            onPrimary = c.accentForeground,
            primaryContainer = c.userSurface,
            onSurface = c.foreground,
            surfaceVariant = c.muted,
            onSurfaceVariant = c.mutedForeground,
            outlineVariant = c.border,
            error = c.destructive,
            onError = c.destructiveForeground,
        ),
        content = {
            CompositionLocalProvider(LocalAIUXTheme provides theme) {
                AIUXElementTheme(content)
            }
        },
    )
}

/**
 * The element palette for this theme's colour roles. Syntax colours, which AIUX
 * has no roles for, follow the background's lightness.
 */
fun AIUXTheme.toAIEPalette(): AIEPalette {
    val c = colors
    val base = if (c.background.luminance() < 0.5f) AIEPalette.Dark else AIEPalette.Light
    return base.copy(
        background = c.background,
        foreground = c.foreground,
        card = c.surface,
        cardForeground = c.foreground,
        popover = c.surfaceElevated,
        popoverForeground = c.foreground,
        primary = c.accent,
        primaryForeground = c.accentForeground,
        secondary = c.muted,
        secondaryForeground = c.foreground,
        muted = c.muted,
        mutedForeground = c.mutedForeground,
        accent = c.muted,
        accentForeground = c.foreground,
        destructive = c.destructive,
        success = c.success,
        warning = c.warning,
        border = c.border,
        input = c.border,
        ring = c.accent,
    )
}

/** The element motion for this theme's [AIUXMotion]. */
internal fun AIUXTheme.toAIEMotion(): AIEMotionSettings = when (motion) {
    AIUXMotion.Full -> AIEMotionSettings.Default
    AIUXMotion.Reduced -> AIEMotionSettings.None
}

/** Themes the elements from the current [AIUXTheme]. */
@Composable
internal fun AIUXElementTheme(content: @Composable () -> Unit) {
    val palette = AIUX.theme.toAIEPalette()
    // The AIUX theme already chose its scheme, so both slots get the same palette.
    AIETheme(
        light = palette,
        dark = palette,
        motion = AIUX.theme.toAIEMotion(),
        fonts = AIUX.theme.fonts,
        content = content,
    )
}

private fun Color.luminance(): Float {
    // Relative luminance approximation for light/dark scheme selection.
    return (0.2126f * red + 0.7152f * green + 0.0722f * blue)
}
