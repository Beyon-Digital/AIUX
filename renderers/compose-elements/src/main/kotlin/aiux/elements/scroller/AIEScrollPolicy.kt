package aiux.elements.scroller

/** Where a message scroller opens. */
enum class AIEScrollPosition { Start, End, LastAnchor }

/** A reposition the scroller must make because its rows changed. */
internal sealed interface AIEScrollMove {
    /** Opening position: the first row. */
    data object Start : AIEScrollMove

    /** Opening position: the end of the content. */
    data object End : AIEScrollMove

    /** Put the anchor row near the top. [settle] is true for a newly arrived anchor, which may animate. */
    data class Anchor(val index: Int, val settle: Boolean) : AIEScrollMove

    /** Keep the first visible row in place after it moved too far for the lazy list to find it. */
    data class Hold(val index: Int) : AIEScrollMove
}

/**
 * Follow and anchor decisions, free of Compose so they can be unit tested. Sizes are in pixels.
 *
 * Following always means "stay at the physical end of the list". A trailing spacer sized by
 * [requiredSpacer] makes that end coincide with the anchored position until the reply is long
 * enough to fill the viewport, so follow takes over without a separate hand-off.
 */
internal class AIEScrollPolicy(
    following: Boolean = false,
    pinnedKey: Any? = null,
    private var restored: Boolean = false,
) {
    /** True while new content should keep the reader at the end. */
    var following: Boolean = following
        private set

    /** The anchor row the trailing spacer is sized for, if any. */
    var pinnedKey: Any? = pinnedKey
        private set

    var keys: List<Any> = emptyList()
        private set

    var userScrolling: Boolean = false
        private set

    /** Set when [following] must be decided from the next settled layout. */
    private var judgePending = false

    /** Call on every composition. Returns null when the reader's position should be left alone. */
    fun submit(
        newKeys: List<Any>,
        isAnchor: (Int) -> Boolean,
        defaultPosition: AIEScrollPosition,
        firstVisibleIndex: Int,
    ): AIEScrollMove? {
        val old = keys
        if (newKeys == old) return null
        keys = newKeys

        if (newKeys.isEmpty()) {
            // Keep restored state while a host is still reloading its rows.
            if (!restored) reset()
            return null
        }
        if (restored) {
            restored = false
            if (pinnedKey != null && pinnedKey !in newKeys) pinnedKey = null
            return null
        }
        if (old.isEmpty()) return open(isAnchor, defaultPosition)

        val known = old.toHashSet()
        val firstKnown = newKeys.indexOfFirst { it in known }
        // Nothing in common: a different conversation.
        if (firstKnown < 0) return open(isAnchor, defaultPosition)

        val anchor = lastAnchor(isAnchor)
        // An anchor older than every known row is prepended history, not a new turn.
        if (anchor > firstKnown && newKeys[anchor] !in known) {
            val renamed = newKeys.size == old.size && pinnedKey != null &&
                old.indexOf(pinnedKey) == anchor && pinnedKey !in newKeys
            pinnedKey = newKeys[anchor]
            if (renamed) return null
            following = true
            userScrolling = false
            judgePending = false
            return AIEScrollMove.Anchor(anchor, settle = true)
        }

        if (pinnedKey != null && pinnedKey !in newKeys) {
            pinnedKey = if (anchor >= 0) newKeys[anchor] else null
        }

        val held = old.getOrNull(firstVisibleIndex) ?: return null
        val moved = newKeys.indexOf(held)
        return if (moved - firstVisibleIndex > KeyLookupReach) AIEScrollMove.Hold(moved) else null
    }

    private fun open(isAnchor: (Int) -> Boolean, position: AIEScrollPosition): AIEScrollMove {
        reset()
        val anchor = if (position == AIEScrollPosition.LastAnchor) lastAnchor(isAnchor) else -1
        return when {
            position == AIEScrollPosition.Start -> {
                judgePending = true
                AIEScrollMove.Start
            }
            anchor >= 0 -> {
                pinnedKey = keys[anchor]
                judgePending = true
                AIEScrollMove.Anchor(anchor, settle = false)
            }
            else -> {
                following = true
                AIEScrollMove.End
            }
        }
    }

    private fun lastAnchor(isAnchor: (Int) -> Boolean): Int {
        for (index in keys.indices.reversed()) if (isAnchor(index)) return index
        return -1
    }

    private fun reset() {
        following = false
        pinnedKey = null
        userScrolling = false
        judgePending = false
    }

    /**
     * Height of the trailing spacer: what is missing below the pinned anchor for it to sit [peek]
     * from the top. Returns [current] while the answer depends on rows that were never measured.
     */
    fun requiredSpacer(current: Int, viewport: Int, peek: Int, gap: Int, heightOf: (Any) -> Int?): Int {
        val anchor = pinnedKey?.let(keys::indexOf) ?: -1
        if (anchor < 0) return 0
        if (viewport <= 0) return current
        val room = viewport - if (anchor == 0) 0 else peek
        var used = 0
        var complete = true
        for (index in anchor..keys.lastIndex) {
            if (index > anchor) used += gap
            val height = heightOf(keys[index])
            if (height == null) complete = false else used += height
            if (used >= room) return 0
        }
        return if (complete) room - used else current
    }

    /** Touch, fling, wheel, keyboard or accessibility scrolling started. */
    fun onUserScrollStarted() {
        userScrolling = true
        following = false
        judgePending = false
    }

    /** The reader's scroll came to rest. Returning to the end resumes following. */
    fun onUserScrollEnded(atLiveEdge: Boolean) {
        if (!userScrolling) return
        userScrolling = false
        following = atLiveEdge
    }

    /** A jump to the start or to a message releases follow, unless it lands at the end. */
    fun onJump() {
        following = false
        userScrolling = false
        judgePending = true
    }

    fun onScrollToEnd() {
        following = true
        userScrolling = false
        judgePending = false
    }

    /** The button stays hidden while the scroller is taking the reader to the end itself. */
    fun showsScrollToEnd(autoScroll: Boolean, contentBelow: Boolean, scrolling: Boolean): Boolean =
        contentBelow && !scrolling && !(autoScroll && following)

    /** Called once layout and spacer agree. True when the list should be moved to its end. */
    fun onLayout(autoScroll: Boolean, atLiveEdge: Boolean, canScrollForward: Boolean, scrolling: Boolean): Boolean {
        if (scrolling || userScrolling) return false
        if (judgePending || !autoScroll) {
            judgePending = false
            following = atLiveEdge
        }
        return autoScroll && following && canScrollForward
    }

    private companion object {
        /** LazyColumn only searches about this far for the first visible key after a data change. */
        const val KeyLookupReach = 90
    }
}

/** A laid out lazy item. [offset] is measured from the top of the viewport. */
internal data class AIEItemBox(val index: Int, val offset: Int, val size: Int) {
    val end: Int get() = offset + size
}

/** Geometry of a list holding `rows` messages followed by one spacer item. */
internal object AIEScrollGeometry {
    /** Distance to scroll before the bottom of the last message is visible. */
    fun distanceToContentEnd(items: List<AIEItemBox>, rows: Int, viewport: Int, canScrollForward: Boolean): Int {
        if (!canScrollForward || rows <= 0) return 0
        val last = items.firstOrNull { it.index == rows - 1 }
        if (last != null) return (last.end - viewport).coerceAtLeast(0)
        val first = items.firstOrNull() ?: return 0
        return if (first.index >= rows) 0 else Int.MAX_VALUE
    }

    /** Distance to the physical end of the list, spacer included. */
    fun distanceToLiveEdge(
        items: List<AIEItemBox>,
        rows: Int,
        viewport: Int,
        spacer: Int,
        canScrollForward: Boolean,
    ): Int {
        if (!canScrollForward || rows <= 0) return 0
        items.firstOrNull { it.index == rows }?.let { return (it.end - viewport).coerceAtLeast(0) }
        val last = items.firstOrNull { it.index == rows - 1 } ?: return Int.MAX_VALUE
        return (last.end + spacer.coerceAtLeast(0) - viewport).coerceAtLeast(0)
    }

    /** The anchor of the turn being read: the last anchor at or above [line]. */
    fun currentAnchor(items: List<AIEItemBox>, anchors: List<Boolean>, line: Int): Int? {
        val reading = items.lastOrNull { it.index < anchors.size && it.offset <= line } ?: return null
        return (reading.index downTo 0).firstOrNull { anchors[it] }
    }
}
