package aiux.gallery

import aiux.elements.foundation.AIEEvent
import aiux.elements.icons.AIEIcon
import aiux.elements.icons.AIEIconName
import aiux.elements.primitives.AIEButton
import aiux.elements.primitives.AIEButtonSize
import aiux.elements.primitives.AIEButtonVariant
import aiux.elements.primitives.aieHorizontalScrollFade
import aiux.elements.theme.AIE
import aiux.elements.theme.AIESize
import aiux.elements.theme.AIESpace
import aiux.elements.theme.AIETheme
import aiux.elements.theme.AIEType
import android.content.Intent
import android.content.res.Configuration
import android.graphics.Color
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.displayCutout
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.systemBars
import androidx.compose.foundation.layout.union
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextOverflow

/** What is on screen. [element] is null on the list; [case] picks one case of a full screen element. */
private data class GalleryRoute(val element: String? = null, val case: String? = null)

/**
 * Every element with its fixture cases. Deep link:
 * `adb shell am start -n aiux.gallery/.GalleryActivity --es element chat --es theme dark --es case error`
 */
class GalleryActivity : ComponentActivity() {
    private var route by mutableStateOf(GalleryRoute())
    private var dark by mutableStateOf(false)

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val night = resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK
        dark = night == Configuration.UI_MODE_NIGHT_YES
        if (savedInstanceState == null) {
            open(intent)
        } else {
            route = GalleryRoute(savedInstanceState.getString(ElementKey), savedInstanceState.getString(CaseKey))
            dark = savedInstanceState.getBoolean(DarkKey, dark)
        }
        setContent {
            LaunchedEffect(dark) {
                val bars = SystemBarStyle.auto(Color.TRANSPARENT, Color.TRANSPARENT) { dark }
                enableEdgeToEdge(statusBarStyle = bars, navigationBarStyle = bars)
            }
            AIETheme(darkTheme = dark) {
                MaterialTheme(colorScheme = if (dark) darkColorScheme() else lightColorScheme()) {
                    Gallery(
                        route = route,
                        dark = dark,
                        onRoute = { route = it },
                        onToggleTheme = { dark = !dark },
                    )
                }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        open(intent)
    }

    override fun onSaveInstanceState(outState: Bundle) {
        super.onSaveInstanceState(outState)
        outState.putString(ElementKey, route.element)
        outState.putString(CaseKey, route.case)
        outState.putBoolean(DarkKey, dark)
    }

    private fun open(intent: Intent) {
        intent.getStringExtra(ElementKey)?.let { route = GalleryRoute(it, intent.getStringExtra(CaseKey)) }
        when (intent.getStringExtra("theme")) {
            "dark" -> dark = true
            "light" -> dark = false
        }
    }

    private companion object {
        const val ElementKey = "element"
        const val CaseKey = "case"
        const val DarkKey = "dark"
    }
}

@Composable
private fun Gallery(
    route: GalleryRoute,
    dark: Boolean,
    onRoute: (GalleryRoute) -> Unit,
    onToggleTheme: () -> Unit,
) {
    val element = galleryElements.firstOrNull { it.id == route.element }
    var lastEvent by rememberSaveable(element?.id) { mutableStateOf<String?>(null) }
    val onEvent = { event: AIEEvent -> lastEvent = "${event.action} ${event.payload}" }
    BackHandler(enabled = element != null) { onRoute(GalleryRoute()) }

    Column(
        Modifier
            .fillMaxSize()
            .background(AIE.colors.background)
            // Not the keyboard: each screen below pads for it once.
            .windowInsetsPadding(WindowInsets.systemBars.union(WindowInsets.displayCutout)),
    ) {
        GalleryHeader(
            title = element?.title ?: "AIUX elements",
            dark = dark,
            onBack = element?.let { { onRoute(GalleryRoute()) } },
            onToggleTheme = onToggleTheme,
        )
        if (element != null) EventLine(lastEvent)
        HorizontalDivider(color = AIE.colors.border)
        when {
            element == null -> ElementList { onRoute(GalleryRoute(it.id)) }
            else -> key(element.id) {
                val assets = LocalContext.current.assets
                val cases = remember { element.cases(assets) }
                if (element.fullScreen) {
                    FullScreenCases(cases, route.case, { onRoute(route.copy(case = it)) }, onEvent)
                } else {
                    CaseList(cases, onEvent)
                }
            }
        }
    }
}

@Composable
private fun GalleryHeader(title: String, dark: Boolean, onBack: (() -> Unit)?, onToggleTheme: () -> Unit) {
    Row(
        Modifier
            .fillMaxWidth()
            .heightIn(min = AIESpace.s12)
            .padding(horizontal = AIESpace.s2),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(AIESpace.s2),
    ) {
        if (onBack != null) {
            AIEButton(onClick = onBack, variant = AIEButtonVariant.Ghost, size = AIEButtonSize.Sm) {
                Text("Back")
            }
        }
        Text(
            title,
            modifier = Modifier
                .weight(1f)
                .padding(horizontal = AIESpace.s2)
                .semantics { heading() },
            color = AIE.colors.foreground,
            style = AIEType.lg,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
        )
        AIEButton(onClick = onToggleTheme, variant = AIEButtonVariant.Outline, size = AIEButtonSize.Sm) {
            Text(if (dark) "Light theme" else "Dark theme")
        }
    }
}

@Composable
private fun EventLine(event: String?) {
    Text(
        event ?: "No events yet",
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = AIESpace.s4, vertical = AIESpace.s1),
        color = AIE.colors.mutedForeground,
        style = AIEType.monoXs,
        maxLines = 1,
        overflow = TextOverflow.Ellipsis,
    )
}

@Composable
private fun ElementList(onSelect: (GalleryElement) -> Unit) {
    LazyColumn(Modifier.fillMaxSize()) {
        items(galleryElements, key = { it.id }) { element ->
            Row(
                Modifier
                    .fillMaxWidth()
                    .heightIn(min = AIESpace.s12)
                    .clickable(role = Role.Button) { onSelect(element) }
                    .padding(horizontal = AIESpace.s4),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(element.title, Modifier.weight(1f), color = AIE.colors.foreground, style = AIEType.base)
                AIEIcon(AIEIconName.ChevronRight, tint = AIE.colors.mutedForeground)
            }
        }
    }
}

/** Every case, one under another. */
@Composable
private fun CaseList(cases: List<GalleryCase>, onEvent: (AIEEvent) -> Unit) {
    Box(Modifier.fillMaxSize().imePadding(), contentAlignment = Alignment.TopCenter) {
        // Not lazy, so open and pressed state stays while scrolling between cases.
        Column(
            Modifier
                .widthIn(max = AIESize.column)
                .fillMaxWidth()
                .verticalScroll(rememberScrollState())
                .padding(AIESpace.s4),
            verticalArrangement = Arrangement.spacedBy(AIESpace.s6),
        ) {
            cases.forEach { case ->
                key(case.name) {
                    Column(verticalArrangement = Arrangement.spacedBy(AIESpace.s2)) {
                        Text(
                            case.name.replaceFirstChar(Char::uppercase),
                            modifier = Modifier.semantics { heading() },
                            color = AIE.colors.mutedForeground,
                            style = AIEType.xs,
                        )
                        case.content(onEvent, Modifier)
                    }
                }
            }
        }
    }
}

/** One case at a time over the rest of the screen, picked from a row of names. */
@Composable
private fun FullScreenCases(
    cases: List<GalleryCase>,
    selected: String?,
    onSelect: (String) -> Unit,
    onEvent: (AIEEvent) -> Unit,
) {
    val current = cases.firstOrNull { it.name == selected } ?: cases.first()
    val scroll = rememberScrollState()
    Column(Modifier.fillMaxSize()) {
        Row(
            Modifier
                .fillMaxWidth()
                .aieHorizontalScrollFade(scroll)
                .horizontalScroll(scroll)
                .padding(horizontal = AIESpace.s4),
            horizontalArrangement = Arrangement.spacedBy(AIESpace.s2),
        ) {
            cases.forEach { case ->
                val on = case === current
                AIEButton(
                    onClick = { onSelect(case.name) },
                    modifier = Modifier.semantics { this.selected = on },
                    variant = if (on) AIEButtonVariant.Secondary else AIEButtonVariant.Ghost,
                    size = AIEButtonSize.Sm,
                ) { Text(case.name.replaceFirstChar(Char::uppercase)) }
            }
        }
        HorizontalDivider(color = AIE.colors.border)
        key(current.name) {
            current.content(onEvent, Modifier.weight(1f))
        }
    }
}
