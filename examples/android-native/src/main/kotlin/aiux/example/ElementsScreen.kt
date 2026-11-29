package aiux.example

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
import aiux.elements.theme.AIEType
import aiux.gallery.GalleryCase
import aiux.gallery.GalleryElement
import aiux.gallery.galleryElements
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.key
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp

/**
 * Every element with its fixture cases, from the element gallery's registry. Tap an element to
 * see its cases; the top bar's back arrow returns to the list.
 */
@Composable
fun ElementsScreen(
    elementId: String?,
    onOpen: (String) -> Unit,
    modifier: Modifier = Modifier,
) {
    val element = elementId?.let { id -> galleryElements.firstOrNull { it.id == id } }
    if (element == null) {
        ElementList(onOpen, modifier)
    } else {
        ElementDetail(element, modifier)
    }
}

@Composable
private fun ElementList(onOpen: (String) -> Unit, modifier: Modifier) {
    LazyColumn(modifier.fillMaxSize()) {
        items(galleryElements, key = { it.id }) { element ->
            Row(
                Modifier
                    .fillMaxWidth()
                    .heightIn(min = 48.dp)
                    .clickable(role = Role.Button) { onOpen(element.id) }
                    .padding(horizontal = 16.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(element.title, Modifier.weight(1f), color = AIE.colors.foreground, style = AIEType.base)
                AIEIcon(AIEIconName.ChevronRight, tint = AIE.colors.mutedForeground)
            }
            HorizontalDivider(color = AIE.colors.border)
        }
    }
}

@Composable
private fun ElementDetail(element: GalleryElement, modifier: Modifier) {
    val context = LocalContext.current
    var lastEvent by remember(element.id) { mutableStateOf<String?>(null) }
    val onEvent: (AIEEvent) -> Unit = { lastEvent = "${it.action} ${it.payload}" }
    // Cases come from the gallery's fixture assets, decoded once per element.
    val cases = remember(element.id) { element.cases(context.assets) }

    Column(modifier.fillMaxSize()) {
        Text(
            lastEvent ?: "No events yet",
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 16.dp, vertical = 4.dp),
            color = AIE.colors.mutedForeground,
            style = AIEType.monoXs,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
        )
        HorizontalDivider(color = AIE.colors.border)
        if (element.fullScreen) {
            FullScreenCases(cases, onEvent)
        } else {
            CaseColumn(cases, onEvent)
        }
    }
}

/** Every case, one under another. Not lazy, so open and pressed state survive scrolling. */
@Composable
private fun CaseColumn(cases: List<GalleryCase>, onEvent: (AIEEvent) -> Unit) {
    Box(Modifier.fillMaxSize().imePadding(), contentAlignment = Alignment.TopCenter) {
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

/** Full-height elements (the chat) show one case at a time, picked from a row of names. */
@Composable
private fun FullScreenCases(cases: List<GalleryCase>, onEvent: (AIEEvent) -> Unit) {
    var selected by remember(cases) { mutableStateOf(cases.firstOrNull()?.name) }
    val current = cases.firstOrNull { it.name == selected } ?: return
    val scroll = rememberScrollState()
    Column(Modifier.fillMaxSize()) {
        Row(
            Modifier
                .fillMaxWidth()
                .aieHorizontalScrollFade(scroll)
                .horizontalScroll(scroll)
                .padding(horizontal = AIESpace.s4, vertical = AIESpace.s2),
            horizontalArrangement = Arrangement.spacedBy(AIESpace.s2),
        ) {
            cases.forEach { case ->
                val on = case === current
                AIEButton(
                    onClick = { selected = case.name },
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
