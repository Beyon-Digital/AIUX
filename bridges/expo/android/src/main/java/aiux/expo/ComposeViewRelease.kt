package aiux.expo

import androidx.compose.ui.platform.ComposeView
import androidx.compose.ui.platform.ViewCompositionStrategy

/**
 * Ends a view's composition for good. `DisposeOnViewTreeLifecycleDestroyed`
 * observes the lifecycle that owns the view tree, an activity's or a screen's,
 * and that observer holds the view until the lifecycle is destroyed.
 * `disposeComposition` alone leaves it registered; replacing the strategy
 * removes it.
 *
 * A view still attached when React drops it is on screen for a transition, such
 * as a screen being popped. Disposing it now would blank it, so it is disposed
 * when it detaches.
 */
internal fun ComposeView.release() {
    setViewCompositionStrategy(ViewCompositionStrategy.DisposeOnDetachedFromWindow)
    if (!isAttachedToWindow) disposeComposition()
}
