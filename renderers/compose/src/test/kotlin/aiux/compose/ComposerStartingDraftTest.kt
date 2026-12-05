package aiux.compose

import aiux.compose.components.aiuxStartingDraft
import androidx.compose.ui.text.TextRange
import kotlin.test.Test
import kotlin.test.assertEquals

class ComposerStartingDraftTest {
    @Test
    fun startsWithTheHostsDraftAndTheCursorAfterIt() {
        val value = aiuxStartingDraft("Half a")
        assertEquals("Half a", value.text)
        assertEquals(TextRange(6), value.selection)
    }

    @Test
    fun startsEmptyWithoutOne() {
        assertEquals("", aiuxStartingDraft(null).text)
    }
}
