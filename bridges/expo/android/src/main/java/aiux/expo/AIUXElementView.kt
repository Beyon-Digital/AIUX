package aiux.expo

import androidx.compose.ui.platform.LocalContext
import aiux.elements.foundation.AIEEvent
import aiux.elements.theme.AIETheme
import android.content.Context
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.layout
import androidx.compose.ui.platform.ComposeView
import androidx.compose.ui.platform.ViewCompositionStrategy
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.constrainHeight
import expo.modules.kotlin.AppContext
import expo.modules.kotlin.viewevent.EventDispatcher
import expo.modules.kotlin.views.ExpoView

/**
 * Hosts one Compose element behind the Expo view boundary. In intrinsic sizing
 * the content is measured with unbounded height, written to this view's Yoga
 * style (`ShadowNodeProxy.setStyleSize`, width left to Yoga) and also sent as
 * `onContentSize`.
 */
class AIUXElementView(context: Context, appContext: AppContext) :
    ExpoView(context, appContext) {

    /** React Native ignores `requestLayout`; Compose content needs it honoured. */
    override val shouldUseAndroidLayout = true

    private val onElementEvent by EventDispatcher()
    private val onContentSize by EventDispatcher()

    var elementId by mutableStateOf("")
    var propsJson by mutableStateOf("{}")
    var themeJson by mutableStateOf<String?>(null)
    var fill by mutableStateOf(false)

    private var reportedWidth = 0
    private var reportedHeight = -1

    private val composeView = ComposeView(context).apply {
        setViewCompositionStrategy(
            ViewCompositionStrategy.DisposeOnViewTreeLifecycleDestroyed,
        )
        setContent { ElementContent() }
    }

    init {
        addView(
            composeView,
            LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.MATCH_PARENT),
        )
    }

    /** Called when React drops the view; the activity may live much longer. */
    fun dispose() = composeView.release()

    // A ComposeView cannot be measured before it is attached to a window.
    override fun onMeasure(widthMeasureSpec: Int, heightMeasureSpec: Int) {
        if (!isAttachedToWindow) {
            setMeasuredDimension(
                MeasureSpec.getSize(widthMeasureSpec),
                MeasureSpec.getSize(heightMeasureSpec),
            )
            return
        }
        super.onMeasure(widthMeasureSpec, heightMeasureSpec)
    }

    override fun onLayout(changed: Boolean, l: Int, t: Int, r: Int, b: Int) {
        if (!isAttachedToWindow) return
        super.onLayout(changed, l, t, r, b)
    }

    // React Native also lays out detached views (rows a list has clipped), and
    // nothing lays them out again when they come back, so the passes skipped
    // above are redone here. Posted by `requestLayout`: the children are not
    // attached yet.
    override fun onAttachedToWindow() {
        super.onAttachedToWindow()
        requestLayout()
    }

    @Composable
    private fun ElementContent() {
        val element = elementId
        if (element.isEmpty()) return
        val systemDark = isSystemInDarkTheme()
        val theme = remember(themeJson, systemDark) {
            AIUXElementTheme.parse(themeJson, systemDark)
        }
        // Chat scrolls its own content, so it never sizes to it.
        val fills = fill || element == "chat"

        val context = LocalContext.current
        val fonts = remember(themeJson) { AIUXFontsJson.parse(themeJson, context) }
        AIETheme(darkTheme = theme.dark, light = theme.light, dark = theme.darkPalette, fonts = fonts) {
            Box(if (fills) Modifier.fillMaxSize() else Modifier.intrinsicHeight()) {
                // Local state (open, draft) never carries over to another element.
                key(element) {
                    AIUXElementContent(
                        element = element,
                        propsJson = propsJson,
                        onEvent = ::emit,
                        modifier = if (fills) Modifier.fillMaxSize() else Modifier.fillMaxWidth(),
                    )
                }
            }
        }
    }

    /** Measures at the content's own height, whatever height the host has. */
    private fun Modifier.intrinsicHeight(): Modifier = layout { measurable, constraints ->
        val placeable = measurable.measure(
            constraints.copy(minHeight = 0, maxHeight = Constraints.Infinity),
        )
        report(placeable.width, placeable.height)
        // Staying within the constraints keeps the content pinned to the top.
        layout(placeable.width, constraints.constrainHeight(placeable.height)) {
            placeable.place(0, 0)
        }
    }

    private fun report(widthPx: Int, heightPx: Int) {
        // A zero width means Yoga has not laid the view out: the height is not real.
        if (widthPx <= 0) return
        if (widthPx == reportedWidth && heightPx == reportedHeight) return
        // The proxy drops updates until Fabric hands over the state; retry then.
        if (stateWrapper != null) {
            reportedWidth = widthPx
            reportedHeight = heightPx
        }
        val density = resources.displayMetrics.density
        val width = (widthPx / density).toDouble()
        val height = (heightPx / density).toDouble()
        shadowNodeProxy.setStyleSize(null, height)
        // Posted: events must not dispatch from inside a measure pass.
        post { onContentSize(mapOf("width" to width, "height" to height)) }
    }

    private fun emit(event: AIEEvent) {
        onElementEvent(
            mapOf(
                "action" to event.action,
                "payloadJson" to event.payload.toString(),
            ),
        )
    }
}
