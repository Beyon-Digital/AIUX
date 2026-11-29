package aiux.elements

import aiux.elements.primitives.AIEButtonSize
import aiux.elements.primitives.AIEOpenState
import aiux.elements.primitives.AIETraceStatus
import aiux.elements.primitives.aieIsOpen
import aiux.elements.primitives.aieScrollFadeSize
import aiux.elements.primitives.aieShimmerCenter
import aiux.elements.primitives.aieTraceStatusLabel
import androidx.compose.runtime.saveable.SaverScope
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

class AIEPrimitivesCoreTest {

    @Test
    fun automaticValueAppliesUntilTheReaderChooses() {
        assertTrue(aieIsOpen(userChoice = null, automatic = true))
        assertFalse(aieIsOpen(userChoice = null, automatic = false))
    }

    @Test
    fun readerChoiceWins() {
        assertFalse(aieIsOpen(userChoice = false, automatic = true))
        assertTrue(aieIsOpen(userChoice = true, automatic = false))
    }

    @Test
    fun openStateFollowsAutomaticThenKeepsTheChoice() {
        val state = AIEOpenState()
        assertTrue(state.isOpen(automatic = true))
        assertFalse(state.isOpen(automatic = false))
        state.choose(true)
        assertTrue(state.isOpen(automatic = false))
        state.choose(false)
        assertFalse(state.isOpen(automatic = true))
    }

    @Test
    fun openStateSurvivesSaveAndRestore() {
        listOf(null, false, true).forEach { choice ->
            val saved = with(AIEOpenState.Saver) { SaverScope { true }.save(AIEOpenState(choice)) }!!
            assertEquals(choice, AIEOpenState.Saver.restore(saved)!!.userChoice)
        }
    }

    @Test
    fun scrollFadeIsTwelvePercentCapped() {
        assertEquals(12f, aieScrollFadeSize(100f, 40f), 0.001f)
        assertEquals(40f, aieScrollFadeSize(1000f, 40f))
        assertEquals(0f, aieScrollFadeSize(0f, 40f))
    }

    @Test
    fun shimmerSweepsInReadingDirection() {
        assertEquals(-50f, aieShimmerCenter(0f, width = 100f, halfBand = 50f, rtl = false))
        assertEquals(150f, aieShimmerCenter(1f, width = 100f, halfBand = 50f, rtl = false))
        assertEquals(150f, aieShimmerCenter(0f, width = 100f, halfBand = 50f, rtl = true))
        assertEquals(-50f, aieShimmerCenter(1f, width = 100f, halfBand = 50f, rtl = true))
    }

    @Test
    fun buttonHeightsMatchTheSpec() {
        assertEquals(listOf(40f, 32f, 24f, 40f, 32f, 24f), AIEButtonSize.entries.map { it.height.value })
    }

    @Test
    fun everyNonDoneTraceStatusIsSpoken() {
        assertNull(aieTraceStatusLabel(AIETraceStatus.Done))
        AIETraceStatus.entries.filter { it != AIETraceStatus.Done }.forEach {
            assertTrue(!aieTraceStatusLabel(it).isNullOrBlank())
        }
    }
}
