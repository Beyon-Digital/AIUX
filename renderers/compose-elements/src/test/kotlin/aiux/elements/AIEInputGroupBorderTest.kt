package aiux.elements

import aiux.elements.primitives.aieInputGroupBorder
import androidx.compose.foundation.BorderStroke
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import kotlin.test.Test
import kotlin.test.assertEquals

class AIEInputGroupBorderTest {

    @Test
    fun focusTurnsTheBorderIntoATwoDpRing() {
        assertEquals(BorderStroke(1.dp, Color.Gray), aieInputGroupBorder(false, Color.Gray, Color.Blue))
        assertEquals(BorderStroke(2.dp, Color.Blue), aieInputGroupBorder(true, Color.Gray, Color.Blue))
    }
}
