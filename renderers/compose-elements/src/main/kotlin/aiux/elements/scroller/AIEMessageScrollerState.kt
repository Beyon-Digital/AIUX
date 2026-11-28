package aiux.elements.scroller

import androidx.compose.foundation.interaction.DragInteraction
import androidx.compose.foundation.lazy.LazyListLayoutInfo
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Stable
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.Saver
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.runtime.snapshots.Snapshot
import androidx.compose.runtime.withFrameNanos
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.launch

/** Spacer height meaning "one viewport", used until the rows below a new anchor are measured. */
internal const val FillSpacer = -1

private data class ScrollerRows(val keys: List<Any>, val anchors: List<Boolean>)

private data class ScrollerFrame(
    val rows: Int,
    val viewport: Int,
    val spacer: Int,
    val requiredSpacer: Int,
    /** False while the laid out spacer still has its previous height. */
    val spacerLaidOut: Boolean,
    val canScrollForward: Boolean,
    val contentBelow: Boolean,
    val atLiveEdge: Boolean,
    val autoScroll: Boolean,
    val commandsFinished: Int,
)

/** Creates the state of an [AIEMessageScroller]. Scroll position survives configuration changes. */
@Composable
fun rememberAIEMessageScrollerState(): AIEMessageScrollerState {
    val list = rememberLazyListState()
    val scope = rememberCoroutineScope()
    val policy = rememberSaveable(saver = PolicySaver) { AIEScrollPolicy() }
    return remember(list, scope, policy) { AIEMessageScrollerState(list, scope, policy) }
}

private val PolicySaver = Saver<AIEScrollPolicy, ArrayList<Any?>>(
    save = { if (it.keys.isEmpty()) null else arrayListOf(it.following, it.pinnedKey) },
    restore = { AIEScrollPolicy(following = it[0] as Boolean, pinnedKey = it[1], restored = true) },
)

/** Scroll position and commands of an [AIEMessageScroller]. Use one state per scroller. */
@Stable
class AIEMessageScrollerState internal constructor(
    internal val list: LazyListState,
    private val scope: CoroutineScope,
    private val policy: AIEScrollPolicy,
) {
    private var rows by mutableStateOf(ScrollerRows(emptyList(), emptyList()))
    private var autoScroll by mutableStateOf(false)
    private var reduceMotion = false
    private var peekPx = 0
    private var edgePx = 0
    private var gapPx = 0

    internal var spacerPx by mutableIntStateOf(if (policy.pinnedKey != null) FillSpacer else 0)
        private set

    internal var showScrollToEnd by mutableStateOf(false)
        private set

    private val heights = mutableStateMapOf<Any, Int>()
    private var pendingSettle: Int? = null
    private var activeCommands = 0
    private var finishedCommands by mutableIntStateOf(0)

    /** True when there is content above the viewport. */
    val canScrollToStart: Boolean by derivedStateOf {
        list.firstVisibleItemIndex > 0 || list.firstVisibleItemScrollOffset > edgePx
    }

    /** True when part of the last message, or more, is below the viewport. */
    val canScrollToEnd: Boolean by derivedStateOf {
        val info = list.layoutInfo
        AIEScrollGeometry.distanceToContentEnd(
            info.boxes(), info.totalItemsCount - 1, info.viewportSize.height, list.canScrollForward,
        ) > edgePx
    }

    /** Key of the anchor row that starts the turn being read, or null above the first anchor. */
    val currentAnchorKey: Any? by derivedStateOf {
        val current = rows
        AIEScrollGeometry.currentAnchor(list.layoutInfo.boxes(), current.anchors, peekPx + edgePx)
            ?.let(current.keys::getOrNull)
    }

    /** Keys of the rows intersecting the viewport, top to bottom. */
    val visibleKeys: List<Any> by derivedStateOf {
        val info = list.layoutInfo
        info.visibleItemsInfo
            .filter {
                it.index < info.totalItemsCount - 1 &&
                    it.offset + it.size > 0 && it.offset < info.viewportSize.height
            }
            .map { it.key }
    }

    /** Moves to the end and resumes following. */
    fun scrollToEnd() {
        if (rows.keys.isEmpty()) return
        policy.onScrollToEnd()
        // An unmeasured spacer would put blank space on screen, so go to its anchor first.
        val anchor = policy.pinnedKey?.let(rows.keys::indexOf) ?: -1
        if (spacerPx == FillSpacer && anchor >= 0) {
            moveTo(anchor, anchorOffset(anchor))
        } else {
            moveTo(rows.keys.size, 0)
        }
    }

    /** Moves to the first row and stops following. */
    fun scrollToStart() {
        if (rows.keys.isEmpty()) return
        policy.onJump()
        moveTo(0, 0)
    }

    /** Moves the row with [key] near the top. Returns false when there is no such row. */
    fun scrollToMessage(key: Any): Boolean {
        val index = rows.keys.indexOf(key)
        if (index < 0) return false
        policy.onJump()
        moveTo(index, anchorOffset(index))
        return true
    }

    internal fun configure(autoScroll: Boolean, reduceMotion: Boolean, peekPx: Int, edgePx: Int, gapPx: Int) {
        this.autoScroll = autoScroll
        this.reduceMotion = reduceMotion
        this.peekPx = peekPx
        this.edgePx = edgePx
        this.gapPx = gapPx
    }

    /**
     * Runs during composition, ahead of the list's measure pass, so that an opening position is
     * in place for the first frame.
     */
    internal fun submit(keys: List<Any>, anchors: List<Boolean>, defaultPosition: AIEScrollPosition) {
        Snapshot.withoutReadObservation {
            val move = policy.submit(keys, anchors::get, defaultPosition, list.firstVisibleItemIndex)
            val next = ScrollerRows(keys, anchors)
            if (rows != next) rows = next
            if (policy.pinnedKey == null && spacerPx != 0) spacerPx = 0
            when (move) {
                null -> Unit
                AIEScrollMove.Start -> list.requestScrollToItem(0)
                AIEScrollMove.End -> list.requestScrollToItem(keys.size)
                is AIEScrollMove.Hold ->
                    list.requestScrollToItem(move.index, list.firstVisibleItemScrollOffset)
                is AIEScrollMove.Anchor -> {
                    spacerPx = FillSpacer
                    if (move.settle && !reduceMotion) {
                        pendingSettle = move.index
                    } else {
                        pendingSettle = null
                        list.requestScrollToItem(move.index, anchorOffset(move.index))
                    }
                }
            }
        }
    }

    /** Starts the animation toward a new anchor once its composition has been applied. */
    internal fun settle() {
        val index = pendingSettle ?: return
        pendingSettle = null
        command {
            withFrameNanos { }
            list.animateScrollToItem(index, anchorOffset(index))
        }
    }

    internal fun onRowMeasured(key: Any, height: Int) {
        Snapshot.withoutReadObservation {
            if (heights[key] != height) heights[key] = height
        }
    }

    /** Watches input and layout for as long as the scroller is on screen. */
    internal suspend fun observe(): Unit = coroutineScope {
        launch {
            list.interactionSource.interactions.collect {
                when (it) {
                    is DragInteraction.Start -> policy.onUserScrollStarted()
                    is DragInteraction.Stop, is DragInteraction.Cancel ->
                        if (!list.isScrollInProgress) policy.onUserScrollEnded(atLiveEdge())
                }
            }
        }
        launch {
            // Wheel, keyboard and accessibility scrolls have no drag interaction. Any scroll
            // that is not one of ours belongs to the reader.
            snapshotFlow { list.isScrollInProgress }.collect { moving ->
                if (!moving) {
                    policy.onUserScrollEnded(atLiveEdge())
                } else if (activeCommands == 0) {
                    policy.onUserScrollStarted()
                }
            }
        }
        launch { snapshotFlow(::frame).collect(::onFrame) }
    }

    private fun frame(): ScrollerFrame {
        val info = list.layoutInfo
        val spacer = spacerPx
        return ScrollerFrame(
            rows = info.totalItemsCount - 1,
            viewport = info.viewportSize.height,
            spacer = spacer,
            requiredSpacer = policy.requiredSpacer(
                spacer, info.viewportSize.height, peekPx, gapPx, heights::get,
            ),
            spacerLaidOut = info.visibleItemsInfo.none {
                it.index == info.totalItemsCount - 1 && it.size != spacer
            },
            canScrollForward = list.canScrollForward,
            contentBelow = canScrollToEnd,
            atLiveEdge = atLiveEdge(),
            autoScroll = autoScroll,
            commandsFinished = finishedCommands,
        )
    }

    private fun onFrame(frame: ScrollerFrame) {
        // Skip a frame measured before the latest rows reached the list.
        if (frame.viewport <= 0 || frame.rows != rows.keys.size) return
        if (frame.requiredSpacer != frame.spacer) {
            spacerPx = frame.requiredSpacer
            return
        }
        if (frame.spacer != FillSpacer && frame.spacerLaidOut) {
            val follow = policy.onLayout(
                autoScroll = frame.autoScroll,
                atLiveEdge = frame.atLiveEdge,
                canScrollForward = frame.canScrollForward,
                scrolling = activeCommands > 0,
            )
            if (follow) list.requestScrollToItem(frame.rows)
        }
        showScrollToEnd = policy.showsScrollToEnd(frame.autoScroll, frame.contentBelow, activeCommands > 0)
    }

    private fun atLiveEdge(): Boolean {
        val info = list.layoutInfo
        return AIEScrollGeometry.distanceToLiveEdge(
            info.boxes(), info.totalItemsCount - 1, info.viewportSize.height, spacerPx,
            list.canScrollForward,
        ) <= edgePx
    }

    private fun anchorOffset(index: Int): Int = if (index == 0) 0 else -peekPx

    private fun moveTo(index: Int, offset: Int) = command {
        if (reduceMotion) list.scrollToItem(index, offset) else list.animateScrollToItem(index, offset)
    }

    /** Runs one of our own scrolls. A touch cancels it through the list's scroll priority. */
    private fun command(block: suspend () -> Unit) {
        activeCommands++
        scope.launch { block() }.invokeOnCompletion {
            activeCommands--
            finishedCommands++
        }
    }
}

private fun LazyListLayoutInfo.boxes(): List<AIEItemBox> =
    visibleItemsInfo.map { AIEItemBox(it.index, it.offset, it.size) }
