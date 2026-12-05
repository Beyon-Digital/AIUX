package aiux.compose

import aiux.elements.theme.AIEFonts
import androidx.compose.ui.text.font.FontFamily
import kotlin.test.Test
import kotlin.test.assertEquals

class ThemeFontsTest {
    @Test
    fun hostFontsReachTheTypeRolesAndTheElements() {
        val fonts = AIEFonts(sans = FontFamily.Serif, mono = FontFamily.Cursive)
        val theme = AIUXTheme.light().withFonts(fonts)
        assertEquals(FontFamily.Serif, theme.typography.body.fontFamily)
        assertEquals(FontFamily.Serif, theme.typography.title.fontFamily)
        assertEquals(FontFamily.Cursive, theme.typography.code.fontFamily)
        assertEquals(fonts, theme.fonts)
    }

    @Test
    fun withoutThemNothingChanges() {
        val plain = AIUXTheme.light()
        assertEquals(plain.typography, plain.withFonts(AIEFonts()).typography)
    }
}
