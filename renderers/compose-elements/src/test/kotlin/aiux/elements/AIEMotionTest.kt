package aiux.elements

import aiux.elements.primitives.aieCollapseDurationMs
import aiux.elements.theme.AIEMotionSettings
import aiux.elements.theme.aieResolveMotion
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith

class AIEMotionTest {

    private val custom = AIEMotionSettings(collapseOpen = 300, collapseClose = 250)

    @Test
    fun defaultsFollowTheTokens() {
        assertEquals(200, AIEMotionSettings.Default.collapseOpen)
        assertEquals(160, AIEMotionSettings.Default.collapseClose)
    }

    @Test
    fun noneIsZeroInBothDirections() {
        assertEquals(0, AIEMotionSettings.None.collapseOpen)
        assertEquals(0, AIEMotionSettings.None.collapseClose)
    }

    @Test
    fun reducedMotionForcesNoneWhateverTheSettings() {
        assertEquals(AIEMotionSettings.None, aieResolveMotion(AIEMotionSettings.Default, reduceMotion = true))
        assertEquals(AIEMotionSettings.None, aieResolveMotion(custom, reduceMotion = true))
    }

    @Test
    fun settingsApplyWhenMotionIsAllowed() {
        assertEquals(custom, aieResolveMotion(custom, reduceMotion = false))
    }

    @Test
    fun durationFollowsTheDirectionAfterResolving() {
        val open = aieCollapseDurationMs(true, aieResolveMotion(custom, reduceMotion = false))
        val close = aieCollapseDurationMs(false, aieResolveMotion(custom, reduceMotion = false))
        assertEquals(300, open)
        assertEquals(250, close)
    }

    @Test
    fun reducedMotionResolvesBothDirectionsToZero() {
        val resolved = aieResolveMotion(custom, reduceMotion = true)
        assertEquals(0, aieCollapseDurationMs(open = true, settings = resolved))
        assertEquals(0, aieCollapseDurationMs(open = false, settings = resolved))
    }

    @Test
    fun negativeDurationsAreRejected() {
        assertFailsWith<IllegalArgumentException> { AIEMotionSettings(collapseOpen = -1) }
        assertFailsWith<IllegalArgumentException> { AIEMotionSettings(collapseClose = -1) }
    }
}
