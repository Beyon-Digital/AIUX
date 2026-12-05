package aiux.elements.theme

import androidx.compose.runtime.Composable
import androidx.compose.runtime.ReadOnlyComposable
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight

/** The type scale before the host's fonts. */
internal object AIEBaseType {
    val xs = TextStyle(fontSize = AIEText.xsSize, lineHeight = AIEText.xsLine)
    val sm = TextStyle(fontSize = AIEText.smSize, lineHeight = AIEText.smLine)
    val base = TextStyle(fontSize = AIEText.baseSize, lineHeight = AIEText.baseLine)
    val lg = TextStyle(fontSize = AIEText.lgSize, lineHeight = AIEText.lgLine, fontWeight = FontWeight.Medium)
    val xl = TextStyle(fontSize = AIEText.xlSize, lineHeight = AIEText.xlLine, fontWeight = FontWeight.SemiBold)
    val xl2 = TextStyle(fontSize = AIEText.xl2Size, lineHeight = AIEText.xl2Line, fontWeight = FontWeight.SemiBold)
}

/** Type scale from the design tokens, in the theme's fonts. Sizes are sp, so they follow font scaling. */
object AIEType {
    val xs: TextStyle @Composable @ReadOnlyComposable get() = themed(AIEBaseType.xs, AIEFontRole.Sans)
    val sm: TextStyle @Composable @ReadOnlyComposable get() = themed(AIEBaseType.sm, AIEFontRole.Sans)
    val base: TextStyle @Composable @ReadOnlyComposable get() = themed(AIEBaseType.base, AIEFontRole.Sans)
    val lg: TextStyle @Composable @ReadOnlyComposable get() = themed(AIEBaseType.lg, AIEFontRole.Sans)
    val xl: TextStyle @Composable @ReadOnlyComposable get() = themed(AIEBaseType.xl, AIEFontRole.Heading)
    val xl2: TextStyle @Composable @ReadOnlyComposable get() = themed(AIEBaseType.xl2, AIEFontRole.Heading)
    val mono: TextStyle @Composable @ReadOnlyComposable get() = themed(AIEBaseType.sm, AIEFontRole.Mono)
    val monoXs: TextStyle @Composable @ReadOnlyComposable get() = themed(AIEBaseType.xs, AIEFontRole.Mono)

    @Composable
    @ReadOnlyComposable
    private fun themed(style: TextStyle, role: AIEFontRole): TextStyle = LocalAIEFonts.current.resolve(style, role)
}
