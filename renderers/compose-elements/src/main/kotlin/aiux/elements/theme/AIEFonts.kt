package aiux.elements.theme

import androidx.compose.runtime.Immutable
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily

/** Custom fonts for the elements. A missing family keeps the system font. */
@Immutable
data class AIEFonts(
    /** Body text, labels and the composer. */
    val sans: FontFamily? = null,
    /** The two heading sizes; falls back to [sans]. */
    val heading: FontFamily? = null,
    /** Code and other fixed-width text. */
    val mono: FontFamily? = null,
)

internal enum class AIEFontRole { Sans, Heading, Mono }

internal fun AIEFonts.resolve(style: TextStyle, role: AIEFontRole): TextStyle {
    val family = when (role) {
        AIEFontRole.Sans -> sans
        AIEFontRole.Heading -> heading ?: sans
        AIEFontRole.Mono -> mono ?: FontFamily.Monospace
    }
    return if (family == null) style else style.copy(fontFamily = family)
}

internal val LocalAIEFonts = staticCompositionLocalOf { AIEFonts() }
