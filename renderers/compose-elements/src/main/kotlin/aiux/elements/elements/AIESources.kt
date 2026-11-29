package aiux.elements.elements

import aiux.elements.foundation.AIEEvent
import aiux.elements.foundation.AIEEventHandler
import aiux.elements.icons.AIEIcon
import aiux.elements.icons.AIEIconName
import aiux.elements.model.AIESourceData
import aiux.elements.model.AIESourcesData
import aiux.elements.primitives.AIETraceCollapsible
import aiux.elements.primitives.aieFocusRing
import aiux.elements.theme.AIE
import aiux.elements.theme.AIERadius
import aiux.elements.theme.AIESpace
import aiux.elements.theme.AIEType
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsFocusedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.material3.ripple
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextOverflow
import java.net.URI
import java.net.URISyntaxException

// Presentation: pure, no Compose.

/** One row per URL: the first source with a given URL wins. */
internal fun aieSourcesUnique(sources: List<AIESourceData>): List<AIESourceData> =
    sources.distinctBy { it.url.ifEmpty { "id:${it.id}" } }

/** "Used 1 source" or "Used N sources". */
internal fun aieSourcesTitle(count: Int): String =
    "Used $count ${if (count == 1) "source" else "sources"}"

/** The title when present and not empty, else the host of the URL. */
internal fun aieSourceTitle(source: AIESourceData): String =
    source.title?.takeIf { it.isNotEmpty() } ?: aieSourceHost(source.url)

/** The host name, or the whole URL when it has none (as the web twin's `hostName`). */
internal fun aieSourceHost(url: String): String = try {
    URI(url).host?.takeIf { it.isNotEmpty() } ?: url
} catch (e: URISyntaxException) {
    url
}

/** Emitted when a row is pressed. */
internal fun aieSourceOpenEvent(source: AIESourceData): AIEEvent =
    AIEEvent.of("aiux.citation.open", "sourceId" to source.id, "url" to source.url)

// Slot components.

/**
 * "Used N sources" as a closed trace row. Open only when [defaultOpen] is set, until the reader toggles.
 * ```
 * AIESources("Used 2 sources") { AIESourceRow("Caching guide") {} }
 * ```
 */
@Composable
fun AIESources(
    title: String,
    modifier: Modifier = Modifier,
    defaultOpen: Boolean? = null,
    content: @Composable ColumnScope.() -> Unit,
) {
    AIETraceCollapsible(
        title = title,
        icon = AIEIconName.Globe,
        automaticOpen = false,
        defaultOpen = defaultOpen,
        modifier = modifier,
        content = content,
    )
}

/** One source row: globe, title, and an arrow that says it leaves the app. 48 dp tall. */
@Composable
fun AIESourceRow(
    title: String,
    modifier: Modifier = Modifier,
    onClick: () -> Unit = {},
) {
    val interaction = remember { MutableInteractionSource() }
    val focused by interaction.collectIsFocusedAsState()
    val muted = AIE.colors.mutedForeground
    Row(
        modifier = modifier
            .fillMaxWidth()
            .heightIn(min = AIESpace.s12)
            .aieFocusRing(focused, AIE.colors.ring, AIERadius.md)
            .clip(RoundedCornerShape(AIERadius.md))
            .clickable(
                interactionSource = interaction,
                indication = ripple(),
                role = Role.Button,
                onClick = onClick,
            )
            .semantics(mergeDescendants = true) {},
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(AIESpace.s2),
    ) {
        AIEIcon(AIEIconName.Globe, tint = muted)
        Text(
            title,
            modifier = Modifier.weight(1f),
            color = muted,
            style = AIEType.sm,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
        )
        AIEIcon(AIEIconName.ArrowUpRight, tint = muted)
    }
}

// Data view.

/** Sources drawn from data, one row per distinct URL. Renders nothing when there are none. */
@Composable
fun AIESourcesView(
    data: AIESourcesData,
    onEvent: AIEEventHandler = {},
    modifier: Modifier = Modifier,
) {
    val sources = aieSourcesUnique(data.sources)
    if (sources.isEmpty()) return

    AIESources(
        title = aieSourcesTitle(sources.size),
        modifier = modifier,
        defaultOpen = data.defaultOpen,
    ) {
        Column(verticalArrangement = Arrangement.spacedBy(AIESpace.s1)) {
            sources.forEach { source ->
                key(source.url) {
                    AIESourceRow(
                        title = aieSourceTitle(source),
                        onClick = { onEvent(aieSourceOpenEvent(source)) },
                    )
                }
            }
        }
    }
}
