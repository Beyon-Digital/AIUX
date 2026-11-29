package aiux.elements

import aiux.elements.primitives.AIEKeyAction
import aiux.elements.primitives.aieConfirmHapticConstant
import aiux.elements.primitives.aieEnterKeyAction
import aiux.elements.primitives.aieInsertNewline
import aiux.elements.primitives.aieIsCompactWidth
import aiux.elements.primitives.aieIsSoftKeyboardEvent
import aiux.elements.primitives.aiePopoverOffset
import android.view.HapticFeedbackConstants
import android.view.KeyCharacterMap
import android.view.KeyEvent
import androidx.compose.ui.text.TextRange
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.IntRect
import androidx.compose.ui.unit.IntSize
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

class AIEInputTest {

    private fun action(
        isEnter: Boolean = true,
        isKeyDown: Boolean = true,
        shift: Boolean = false,
        composing: Boolean = false,
        softKeyboard: Boolean = false,
        repeat: Boolean = false,
    ) = aieEnterKeyAction(isEnter, isKeyDown, shift, composing, softKeyboard, repeat)

    @Test
    fun hardwareEnterSubmits() {
        assertEquals(AIEKeyAction.Submit, action())
    }

    @Test
    fun shiftEnterInsertsANewlineEvenWhenHeld() {
        assertEquals(AIEKeyAction.InsertNewline, action(shift = true))
        assertEquals(AIEKeyAction.InsertNewline, action(shift = true, repeat = true))
    }

    @Test
    fun nothingIsInterceptedDuringImeComposition() {
        listOf(false, true).forEach { shift ->
            listOf(false, true).forEach { repeat ->
                assertEquals(AIEKeyAction.PassThrough, action(shift = shift, composing = true, repeat = repeat))
            }
        }
    }

    @Test
    fun softKeyboardReturnIsLeftToTheTextField() {
        assertEquals(AIEKeyAction.PassThrough, action(softKeyboard = true))
        assertEquals(AIEKeyAction.PassThrough, action(softKeyboard = true, shift = true))
    }

    @Test
    fun heldEnterDoesNotSubmitAgain() {
        assertEquals(AIEKeyAction.Consume, action(repeat = true))
    }

    @Test
    fun otherKeysAndKeyUpPassThrough() {
        assertEquals(AIEKeyAction.PassThrough, action(isEnter = false))
        assertEquals(AIEKeyAction.PassThrough, action(isKeyDown = false))
    }

    @Test
    fun softKeyboardEventsAreRecognised() {
        assertTrue(aieIsSoftKeyboardEvent(KeyEvent.FLAG_SOFT_KEYBOARD, deviceId = 3))
        assertTrue(aieIsSoftKeyboardEvent(0, KeyCharacterMap.VIRTUAL_KEYBOARD))
        assertFalse(aieIsSoftKeyboardEvent(0, deviceId = 3))
        assertFalse(aieIsSoftKeyboardEvent(KeyEvent.FLAG_FROM_SYSTEM, deviceId = 0))
    }

    @Test
    fun newlineGoesAtTheCursor() {
        val result = aieInsertNewline(TextFieldValue("abcd", TextRange(2)))
        assertEquals("ab\ncd", result.text)
        assertEquals(TextRange(3), result.selection)
        assertNull(result.composition)
    }

    @Test
    fun newlineReplacesASelectionInEitherDirection() {
        listOf(TextRange(1, 3), TextRange(3, 1)).forEach {
            val result = aieInsertNewline(TextFieldValue("abcd", it))
            assertEquals("a\nd", result.text)
            assertEquals(TextRange(2), result.selection)
        }
    }

    @Test
    fun confirmHapticFallsBackBeforeApi30() {
        assertEquals(HapticFeedbackConstants.CONTEXT_CLICK, aieConfirmHapticConstant(24))
        assertEquals(HapticFeedbackConstants.CONTEXT_CLICK, aieConfirmHapticConstant(29))
        assertEquals(HapticFeedbackConstants.CONFIRM, aieConfirmHapticConstant(30))
    }

    @Test
    fun compactIsBelow600Dp() {
        assertTrue(aieIsCompactWidth(599))
        assertFalse(aieIsCompactWidth(600))
    }

    private val window = IntSize(800, 1000)
    private val content = IntSize(200, 300)

    @Test
    fun popoverSitsBelowTheAnchorStart() {
        val anchor = IntRect(100, 100, 180, 140)
        assertEquals(IntOffset(100, 144), aiePopoverOffset(anchor, window, content, rtl = false, gap = 4))
        val rtlAnchor = IntRect(500, 100, 580, 140)
        assertEquals(IntOffset(380, 144), aiePopoverOffset(rtlAnchor, window, content, rtl = true, gap = 4))
    }

    @Test
    fun popoverFlipsAboveAndStaysInsideTheWindow() {
        val anchor = IntRect(750, 900, 790, 940)
        assertEquals(IntOffset(600, 596), aiePopoverOffset(anchor, window, content, rtl = false, gap = 4))
        val tall = IntSize(200, 950)
        assertEquals(IntOffset(0, 50), aiePopoverOffset(IntRect(0, 500, 40, 540), window, tall, false, 4))
    }
}
