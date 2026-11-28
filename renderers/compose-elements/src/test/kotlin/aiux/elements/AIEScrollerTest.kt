package aiux.elements

import aiux.elements.scroller.AIEItemBox
import aiux.elements.scroller.AIEScrollGeometry
import aiux.elements.scroller.AIEScrollMove
import aiux.elements.scroller.AIEScrollPolicy
import aiux.elements.scroller.AIEScrollPosition
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** Keys starting with "u" are anchors (the user's messages). */
private fun AIEScrollPolicy.rows(
    vararg keys: String,
    position: AIEScrollPosition = AIEScrollPosition.End,
    firstVisible: Int = 0,
): AIEScrollMove? = submit(keys.toList(), { keys[it].startsWith("u") }, position, firstVisible)

private fun AIEScrollPolicy.layout(atEdge: Boolean, canForward: Boolean = !atEdge, autoScroll: Boolean = true) =
    onLayout(autoScroll, atEdge, canForward, scrolling = false)

class AIEScrollerTest {
    @Test
    fun opensAtTheEndAndFollows() {
        val policy = AIEScrollPolicy()
        assertEquals(AIEScrollMove.End, policy.rows("u1", "a1"))
        assertTrue(policy.following)
        assertNull(policy.pinnedKey)
        assertTrue(policy.layout(atEdge = false))
    }

    @Test
    fun opensAtTheStartAndFollowsOnlyWhenEverythingFits() {
        val long = AIEScrollPolicy()
        assertEquals(AIEScrollMove.Start, long.rows("u1", "a1", position = AIEScrollPosition.Start))
        assertFalse(long.layout(atEdge = false))
        assertFalse(long.following)

        val short = AIEScrollPolicy()
        short.rows("u1", position = AIEScrollPosition.Start)
        short.layout(atEdge = true)
        assertTrue(short.following)
    }

    @Test
    fun opensAtTheLastAnchor() {
        val policy = AIEScrollPolicy()
        val move = policy.rows("u1", "a1", "u2", "a2", position = AIEScrollPosition.LastAnchor)
        assertEquals(AIEScrollMove.Anchor(2, settle = false), move)
        assertEquals<Any?>("u2", policy.pinnedKey)
        // A long reply: the reader is not at the end, so nothing moves.
        assertFalse(policy.layout(atEdge = false))
        assertFalse(policy.following)
    }

    @Test
    fun lastAnchorWithoutAnchorsOpensAtTheEnd() {
        val policy = AIEScrollPolicy()
        assertEquals(AIEScrollMove.End, policy.rows("a1", "a2", position = AIEScrollPosition.LastAnchor))
    }

    @Test
    fun opensWhenRowsArriveLateAndAgainForAnotherConversation() {
        val policy = AIEScrollPolicy()
        assertNull(policy.rows())
        assertEquals(AIEScrollMove.End, policy.rows("u1", "a1"))
        assertNull(policy.rows("u1", "a1"))
        assertEquals(AIEScrollMove.End, policy.rows("u8", "a8"))
    }

    @Test
    fun userScrollReleasesAndReturningResumes() {
        val policy = AIEScrollPolicy()
        policy.rows("u1", "a1")
        policy.onUserScrollStarted()
        assertFalse(policy.following)
        assertFalse(policy.layout(atEdge = false))
        policy.onUserScrollEnded(atLiveEdge = false)
        assertFalse(policy.layout(atEdge = false))

        policy.onUserScrollStarted()
        policy.onUserScrollEnded(atLiveEdge = true)
        assertTrue(policy.following)
        assertTrue(policy.layout(atEdge = false))
    }

    @Test
    fun contentThatReachesTheEdgeByItselfDoesNotResume() {
        val policy = AIEScrollPolicy()
        policy.rows("u1", "a1")
        policy.onUserScrollStarted()
        policy.onUserScrollEnded(atLiveEdge = false)
        policy.layout(atEdge = true)
        assertFalse(policy.following)
    }

    @Test
    fun scrollEndWithoutAScrollIsIgnored() {
        val policy = AIEScrollPolicy()
        policy.rows("u1")
        policy.onUserScrollEnded(atLiveEdge = false)
        assertTrue(policy.following)
    }

    @Test
    fun neverMovesWhileAScrollIsRunning() {
        val policy = AIEScrollPolicy()
        policy.rows("u1")
        assertFalse(policy.onLayout(true, atLiveEdge = false, canScrollForward = true, scrolling = true))
        assertTrue(policy.following)
    }

    @Test
    fun withoutAutoScrollNothingFollowsAndTurningItOnDoesNotJump() {
        val policy = AIEScrollPolicy()
        policy.rows("u1", "a1")
        assertFalse(policy.layout(atEdge = false, autoScroll = false))
        assertFalse(policy.layout(atEdge = false, autoScroll = true))
    }

    @Test
    fun buttonResumesAndJumpReleases() {
        val policy = AIEScrollPolicy()
        policy.rows("u1", "a1")
        policy.onJump()
        assertFalse(policy.layout(atEdge = false))
        policy.onScrollToEnd()
        assertTrue(policy.layout(atEdge = false))
        // A jump that lands on the end keeps following.
        policy.onJump()
        policy.layout(atEdge = true)
        assertTrue(policy.following)
    }

    @Test
    fun buttonShowsOnlyWhenTheReaderHasToActToSeeTheEnd() {
        val policy = AIEScrollPolicy()
        policy.rows("u1", "a1")
        assertFalse(policy.showsScrollToEnd(autoScroll = true, contentBelow = true, scrolling = false))
        assertTrue(policy.showsScrollToEnd(autoScroll = false, contentBelow = true, scrolling = false))
        policy.onUserScrollStarted()
        assertTrue(policy.showsScrollToEnd(autoScroll = true, contentBelow = true, scrolling = false))
        assertFalse(policy.showsScrollToEnd(autoScroll = true, contentBelow = false, scrolling = false))
        assertFalse(policy.showsScrollToEnd(autoScroll = true, contentBelow = true, scrolling = true))
    }

    @Test
    fun newAnchorSettlesAndResumesFollow() {
        val policy = AIEScrollPolicy()
        policy.rows("u1", "a1")
        policy.onUserScrollStarted()
        assertEquals(AIEScrollMove.Anchor(2, settle = true), policy.rows("u1", "a1", "u2"))
        assertEquals<Any?>("u2", policy.pinnedKey)
        assertTrue(policy.following)
        assertFalse(policy.userScrolling)
    }

    @Test
    fun newAnchorIsFoundWithItsReplyOrAboveAPersistentFooter() {
        val withReply = AIEScrollPolicy()
        withReply.rows("u1", "a1")
        assertEquals(AIEScrollMove.Anchor(2, true), withReply.rows("u1", "a1", "u2", "a2"))

        val withFooter = AIEScrollPolicy()
        withFooter.rows("u1", "a1", "footer")
        assertEquals(AIEScrollMove.Anchor(2, true), withFooter.rows("u1", "a1", "u2", "footer"))
    }

    @Test
    fun appendedReplyDoesNotResettle() {
        val policy = AIEScrollPolicy()
        policy.rows("u1")
        policy.rows("u1", "a1", "u2")
        assertNull(policy.rows("u1", "a1", "u2", "a2"))
        assertEquals<Any?>("u2", policy.pinnedKey)
    }

    @Test
    fun renamedAnchorStaysPinnedWithoutMoving() {
        val policy = AIEScrollPolicy()
        policy.rows("u1", "a1")
        policy.rows("u1", "a1", "u-local")
        policy.onUserScrollStarted()
        assertNull(policy.rows("u1", "a1", "u-server"))
        assertEquals<Any?>("u-server", policy.pinnedKey)
        assertFalse(policy.following)
    }

    @Test
    fun removedAnchorFallsBackToThePreviousOne() {
        val policy = AIEScrollPolicy()
        policy.rows("u1", "a1")
        policy.rows("u1", "a1", "u2")
        assertNull(policy.rows("u1", "a1"))
        assertEquals<Any?>("u1", policy.pinnedKey)
    }

    @Test
    fun prependedHistoryLeavesThePositionToTheList() {
        val policy = AIEScrollPolicy()
        policy.rows("u5", "a5")
        assertNull(policy.rows("u4", "a4", "u5", "a5"))
        assertNull(policy.pinnedKey)
        // History that holds the only anchor is still not a new turn.
        val noAnchor = AIEScrollPolicy()
        noAnchor.rows("a5")
        assertNull(noAnchor.rows("u4", "a4", "a5"))
    }

    @Test
    fun veryLargePrependHoldsTheVisibleRow() {
        val old = listOf<Any>("x", "y")
        val policy = AIEScrollPolicy()
        policy.submit(old, { false }, AIEScrollPosition.End, 0)
        val next = List<Any>(200) { "h$it" } + old
        assertEquals(AIEScrollMove.Hold(201), policy.submit(next, { false }, AIEScrollPosition.End, 1))
    }

    @Test
    fun restoredStateKeepsThePosition() {
        val policy = AIEScrollPolicy(following = false, pinnedKey = "u1", restored = true)
        assertNull(policy.rows())
        assertNull(policy.rows("u1", "a1"))
        assertEquals<Any?>("u1", policy.pinnedKey)
        assertFalse(policy.following)
    }

    @Test
    fun spacerShrinksAsTheReplyGrowsThenFollowTakesOver() {
        val policy = AIEScrollPolicy()
        policy.rows("u1", "a1")
        policy.rows("u1", "a1", "u2", "a2")
        val heights = mutableMapOf<Any, Int>("u2" to 40, "a2" to 20)
        fun spacer() = policy.requiredSpacer(-1, viewport = 600, peek = 64, gap = 24, heightOf = heights::get)
        assertEquals(600 - 64 - 40 - 24 - 20, spacer())
        heights["a2"] = 300
        assertEquals(600 - 64 - 40 - 24 - 300, spacer())
        heights["a2"] = 900
        assertEquals(0, spacer())
    }

    @Test
    fun spacerWaitsForUnmeasuredRowsUnlessTheViewportIsAlreadyFull() {
        val policy = AIEScrollPolicy()
        policy.rows("u1", "a1")
        policy.rows("u1", "a1", "u2", "a2")
        assertEquals(-1, policy.requiredSpacer(-1, 600, 64, 24) { if (it == "u2") 40 else null })
        assertEquals(0, policy.requiredSpacer(-1, 600, 64, 24) { if (it == "u2") 700 else null })
        assertEquals(-1, policy.requiredSpacer(-1, viewport = 0, peek = 64, gap = 24) { 40 })
    }

    @Test
    fun spacerHasNoPeekAboveTheFirstRowAndNoneWithoutAnAnchor() {
        val first = AIEScrollPolicy()
        first.rows("u1", position = AIEScrollPosition.LastAnchor)
        assertEquals(560, first.requiredSpacer(0, 600, 64, 24) { 40 })

        val none = AIEScrollPolicy()
        none.rows("a1")
        assertEquals(0, none.requiredSpacer(120, 600, 64, 24) { 40 })
    }

    @Test
    fun contentEndIgnoresTheSpacerButTheLiveEdgeDoesNot() {
        // Anchored short reply, scrolled 100 px up: all messages visible, not at the live edge.
        val items = listOf(AIEItemBox(0, 164, 40), AIEItemBox(1, 228, 100), AIEItemBox(2, 328, 372))
        assertEquals(0, AIEScrollGeometry.distanceToContentEnd(items, 2, 600, true))
        assertEquals(100, AIEScrollGeometry.distanceToLiveEdge(items, 2, 600, 372, true))
        assertEquals(0, AIEScrollGeometry.distanceToLiveEdge(items, 2, 600, 372, false))
    }

    @Test
    fun distancesForARowTallerThanTheViewport() {
        val items = listOf(AIEItemBox(1, -200, 1000))
        assertEquals(200, AIEScrollGeometry.distanceToContentEnd(items, 2, 600, true))
        assertEquals(200, AIEScrollGeometry.distanceToLiveEdge(items, 2, 600, 0, true))
        val above = listOf(AIEItemBox(0, 0, 600))
        assertEquals(Int.MAX_VALUE, AIEScrollGeometry.distanceToContentEnd(above, 3, 600, true))
        assertEquals(Int.MAX_VALUE, AIEScrollGeometry.distanceToLiveEdge(above, 3, 600, 0, true))
    }

    @Test
    fun currentAnchorIsTheTurnBeingRead() {
        val anchors = listOf(true, false, true, false)
        val reading = listOf(AIEItemBox(1, -300, 340), AIEItemBox(2, 64, 40), AIEItemBox(3, 128, 400))
        assertEquals(2, AIEScrollGeometry.currentAnchor(reading, anchors, line = 72))
        val earlier = listOf(AIEItemBox(1, -100, 340), AIEItemBox(2, 264, 40))
        assertEquals(0, AIEScrollGeometry.currentAnchor(earlier, anchors, line = 72))
        assertNull(AIEScrollGeometry.currentAnchor(listOf(AIEItemBox(0, 200, 40)), anchors, line = 72))
    }
}
