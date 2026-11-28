package aiux.elements.elements

import aiux.elements.foundation.AIEEvent
import aiux.elements.foundation.AIEEventHandler
import aiux.elements.model.AIESuggestionData
import aiux.elements.model.AIESuggestionItemData
import aiux.elements.primitives.AIEButton
import aiux.elements.primitives.AIEButtonSize
import aiux.elements.primitives.AIEButtonVariant
import aiux.elements.primitives.aieHorizontalScrollFade
import aiux.elements.theme.AIESpace
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.key
import androidx.compose.ui.Modifier

// Presentation: pure.

/** Press sends the prompt, or the label when there is no prompt. */
internal fun aieSuggestionSelectEvent(item: AIESuggestionItemData): AIEEvent =
    AIEEvent.of(
        "aiux.suggestion.select",
        "suggestionId" to item.id,
        "prompt" to (item.prompt ?: item.label),
    )

// Slot components.

/**
 * A horizontal row of suggestions. It scrolls sideways and fades only the edges that hide more.
 * ```
 * AIESuggestions { suggestions.forEach { AIESuggestion(it, onClick = { ... }) } }
 * ```
 */
@Composable
fun AIESuggestions(
    modifier: Modifier = Modifier,
    content: @Composable RowScope.() -> Unit,
) {
    val scroll = rememberScrollState()
    Row(
        modifier = modifier
            .fillMaxWidth()
            .aieHorizontalScrollFade(scroll)
            .horizontalScroll(scroll)
            .padding(vertical = AIESpace.s1),
        horizontalArrangement = Arrangement.spacedBy(AIESpace.s2),
        content = content,
    )
}

/** One outline button. Its width is its content, so it never shrinks in the row. */
@Composable
fun AIESuggestion(
    label: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
) {
    AIEButton(
        onClick = onClick,
        modifier = modifier,
        variant = AIEButtonVariant.Outline,
        size = AIEButtonSize.Sm,
    ) { Text(label) }
}

// Data view.

/** Suggestions drawn from data. Press emits `aiux.suggestion.select`. Renders nothing when empty. */
@Composable
fun AIESuggestionView(
    data: AIESuggestionData,
    onEvent: AIEEventHandler = {},
    modifier: Modifier = Modifier,
) {
    if (data.suggestions.isEmpty()) return
    AIESuggestions(modifier) {
        data.suggestions.forEach { item ->
            key(item.id) {
                AIESuggestion(
                    label = item.label,
                    onClick = { onEvent(aieSuggestionSelectEvent(item)) },
                )
            }
        }
    }
}
