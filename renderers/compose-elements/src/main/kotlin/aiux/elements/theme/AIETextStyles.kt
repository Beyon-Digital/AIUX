package aiux.elements.theme

import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight

/** Type scale from the design tokens. Sizes are sp, so they follow font scaling. */
object AIEType {
    val xs = TextStyle(fontSize = AIEText.xsSize, lineHeight = AIEText.xsLine)
    val sm = TextStyle(fontSize = AIEText.smSize, lineHeight = AIEText.smLine)
    val base = TextStyle(fontSize = AIEText.baseSize, lineHeight = AIEText.baseLine)
    val lg = TextStyle(fontSize = AIEText.lgSize, lineHeight = AIEText.lgLine, fontWeight = FontWeight.Medium)
    val xl = TextStyle(fontSize = AIEText.xlSize, lineHeight = AIEText.xlLine, fontWeight = FontWeight.SemiBold)
    val xl2 = TextStyle(fontSize = AIEText.xl2Size, lineHeight = AIEText.xl2Line, fontWeight = FontWeight.SemiBold)
    val mono = sm.copy(fontFamily = FontFamily.Monospace)
    val monoXs = xs.copy(fontFamily = FontFamily.Monospace)
}
