package aiux.elements

import aiux.elements.theme.AIEBaseType
import aiux.elements.theme.AIEFontRole
import aiux.elements.theme.AIEFonts
import aiux.elements.theme.resolve
import androidx.compose.ui.text.font.FontFamily
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

class AIEFontsTest {
    private val all = AIEFonts(sans = FontFamily.Serif, heading = FontFamily.Cursive, mono = FontFamily.SansSerif)

    @Test
    fun eachRoleTakesItsFamily() {
        assertEquals(FontFamily.Serif, all.resolve(AIEBaseType.sm, AIEFontRole.Sans).fontFamily)
        assertEquals(FontFamily.Cursive, all.resolve(AIEBaseType.xl, AIEFontRole.Heading).fontFamily)
        assertEquals(FontFamily.SansSerif, all.resolve(AIEBaseType.sm, AIEFontRole.Mono).fontFamily)
    }

    @Test
    fun missingFamiliesFallBack() {
        val none = AIEFonts()
        assertNull(none.resolve(AIEBaseType.sm, AIEFontRole.Sans).fontFamily)
        assertEquals(FontFamily.Monospace, none.resolve(AIEBaseType.sm, AIEFontRole.Mono).fontFamily)
        val textOnly = AIEFonts(sans = FontFamily.Serif)
        assertEquals(FontFamily.Serif, textOnly.resolve(AIEBaseType.xl, AIEFontRole.Heading).fontFamily)
    }

    @Test
    fun sizesAreUntouched() {
        assertEquals(AIEBaseType.xl.fontSize, all.resolve(AIEBaseType.xl, AIEFontRole.Heading).fontSize)
    }
}
