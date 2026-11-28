package aiux.elements.elements

import aiux.elements.foundation.AIEEvent
import aiux.elements.foundation.AIEEventHandler
import aiux.elements.icons.AIEIcon
import aiux.elements.icons.AIEIconName
import aiux.elements.model.AIEModelSelectorData
import aiux.elements.primitives.AIEButton
import aiux.elements.primitives.AIEButtonSize
import aiux.elements.primitives.AIEButtonVariant
import aiux.elements.primitives.AIEMenu
import aiux.elements.primitives.AIEMenuGroup
import aiux.elements.primitives.AIEMenuItem
import aiux.elements.theme.AIESpace
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.style.TextOverflow

// Presentation: pure, no Compose.

data class AIEModelSelectorPresentation(
    /** The selected model's name, or "Select model". */
    val title: String,
    /** Models by provider, in order of first appearance, with the selected one checked. */
    val groups: List<AIEMenuGroup>,
    /** Null when there are no efforts to choose from. */
    val effortTitle: String? = null,
    val effortGroups: List<AIEMenuGroup> = emptyList(),
)

fun aieModelSelectorPresentation(data: AIEModelSelectorData): AIEModelSelectorPresentation {
    val title = data.models.firstOrNull { it.id == data.selectedModelId }?.name ?: "Select model"
    val groups = data.models
        .groupBy { it.provider?.takeIf(String::isNotEmpty) }
        .map { (provider, models) ->
            AIEMenuGroup(
                label = provider,
                items = models.map {
                    AIEMenuItem(
                        id = it.id,
                        label = it.name,
                        description = it.description,
                        selected = it.id == data.selectedModelId,
                    )
                },
            )
        }
    val efforts = data.efforts.orEmpty()
    if (efforts.isEmpty()) return AIEModelSelectorPresentation(title, groups)

    return AIEModelSelectorPresentation(
        title = title,
        groups = groups,
        effortTitle = efforts.firstOrNull { it.id == data.selectedEffortId }?.label ?: "Select effort",
        effortGroups = listOf(
            AIEMenuGroup(
                label = "Effort",
                items = efforts.map {
                    AIEMenuItem(id = it.id, label = it.label, selected = it.id == data.selectedEffortId)
                },
            ),
        ),
    )
}

internal fun aieModelSelectEvent(modelId: String): AIEEvent =
    AIEEvent.of("aiux.model.select", "modelId" to modelId)

internal fun aieEffortSelectEvent(effortId: String): AIEEvent =
    AIEEvent.of("aiux.effort.select", "effortId" to effortId)

// Slot components.

/**
 * A ghost button showing the current choice, opening a native menu of radio choices.
 * Use one for the model and another for the effort.
 * ```
 * AIEModelSelector("Fast", groups, onSelect = { id -> select(id) }, accessibilityLabel = "Model: Fast")
 * ```
 */
@Composable
fun AIEModelSelector(
    title: String,
    groups: List<AIEMenuGroup>,
    onSelect: (id: String) -> Unit,
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
    accessibilityLabel: String = title,
) {
    AIEMenu(
        modifier = modifier,
        groups = groups,
        onSelect = onSelect,
        trigger = { open ->
            AIEButton(
                onClick = open,
                variant = AIEButtonVariant.Ghost,
                size = AIEButtonSize.Sm,
                enabled = enabled,
                contentDescription = accessibilityLabel,
            ) {
                Text(
                    title,
                    modifier = Modifier.weight(1f, fill = false),
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                )
                AIEIcon(AIEIconName.ChevronDown)
            }
        },
    )
}

// Data view.

/** The model menu and, when the data has efforts, the effort menu. Renders nothing without models. */
@Composable
fun AIEModelSelectorView(
    data: AIEModelSelectorData,
    onEvent: AIEEventHandler = {},
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
) {
    if (data.models.isEmpty()) return
    val presentation = aieModelSelectorPresentation(data)
    Row(
        modifier = modifier,
        horizontalArrangement = Arrangement.spacedBy(AIESpace.s1),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        AIEModelSelector(
            title = presentation.title,
            groups = presentation.groups,
            onSelect = { onEvent(aieModelSelectEvent(it)) },
            modifier = Modifier.weight(1f, fill = false),
            enabled = enabled,
            accessibilityLabel = "Model: ${presentation.title}",
        )
        presentation.effortTitle?.let { effort ->
            AIEModelSelector(
                title = effort,
                groups = presentation.effortGroups,
                onSelect = { onEvent(aieEffortSelectEvent(it)) },
                modifier = Modifier.weight(1f, fill = false),
                enabled = enabled,
                accessibilityLabel = "Effort: $effort",
            )
        }
    }
}
