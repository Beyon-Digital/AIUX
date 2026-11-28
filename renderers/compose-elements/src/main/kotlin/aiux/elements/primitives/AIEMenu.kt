package aiux.elements.primitives

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.MenuDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import aiux.elements.icons.AIEIcon
import aiux.elements.icons.AIEIconName
import aiux.elements.theme.AIE
import aiux.elements.theme.AIERadius
import aiux.elements.theme.AIESize
import aiux.elements.theme.AIESpace
import aiux.elements.theme.AIEType

/** @param selected non-null makes the item a radio choice; `true` shows the check. */
@Immutable
data class AIEMenuItem(
    val id: String,
    val label: String,
    val description: String? = null,
    val icon: AIEIconName? = null,
    val selected: Boolean? = null,
    val enabled: Boolean = true,
)

@Immutable
data class AIEMenuGroup(
    val label: String? = null,
    val items: List<AIEMenuItem>,
)

/**
 * A dropdown menu anchored to [trigger]. Choosing an item closes it and reports the item id.
 *
 * ```
 * AIEMenu(
 *     trigger = { open -> AIEButton(onClick = open, variant = AIEButtonVariant.Ghost) { Text(model) } },
 *     groups = listOf(AIEMenuGroup("Anthropic", listOf(AIEMenuItem("opus", "Opus", selected = true)))),
 *     onSelect = { id -> select(id) },
 * )
 * ```
 */
@Composable
fun AIEMenu(
    trigger: @Composable (open: () -> Unit) -> Unit,
    groups: List<AIEMenuGroup>,
    onSelect: (id: String) -> Unit,
    modifier: Modifier = Modifier,
) {
    val colors = AIE.colors
    var expanded by rememberSaveable { mutableStateOf(false) }
    val shown = groups.filter { it.items.isNotEmpty() }

    Box(modifier) {
        trigger { expanded = true }
        DropdownMenu(
            expanded = expanded,
            onDismissRequest = { expanded = false },
            shape = RoundedCornerShape(AIERadius.lg),
            containerColor = colors.popover,
            tonalElevation = 0.dp,
            shadowElevation = AIESpace.s1,
            border = BorderStroke(1.dp, colors.border),
        ) {
            shown.forEachIndexed { index, group ->
                if (index > 0) HorizontalDivider(Modifier.padding(vertical = AIESpace.s1), color = colors.border)
                Column(Modifier.selectableGroup()) {
                    group.label?.let {
                        Text(
                            text = it,
                            modifier = Modifier
                                .padding(horizontal = AIESpace.s3, vertical = AIESpace.s2)
                                .semantics { heading() },
                            color = colors.mutedForeground,
                            style = AIEType.xs.copy(fontWeight = FontWeight.Medium),
                        )
                    }
                    group.items.forEach { item ->
                        AIEMenuRow(item) {
                            expanded = false
                            onSelect(item.id)
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun AIEMenuRow(item: AIEMenuItem, onClick: () -> Unit) {
    val colors = AIE.colors
    val choice = item.selected
    DropdownMenuItem(
        text = {
            Column(Modifier.padding(vertical = AIESpace.s1)) {
                Text(item.label, style = AIEType.sm)
                item.description?.let { Text(it, color = colors.mutedForeground, style = AIEType.xs) }
            }
        },
        onClick = onClick,
        modifier = if (choice == null) {
            Modifier
        } else {
            Modifier.semantics {
                role = Role.RadioButton
                selected = choice
            }
        },
        leadingIcon = item.icon?.let { { AIEIcon(it) } },
        // Unselected choices keep the check's space so labels do not shift.
        trailingIcon = choice?.let {
            { if (it) AIEIcon(AIEIconName.Check) else Spacer(Modifier.size(AIESize.icon)) }
        },
        enabled = item.enabled,
        colors = MenuDefaults.itemColors(
            textColor = colors.popoverForeground,
            leadingIconColor = colors.popoverForeground,
            trailingIconColor = colors.popoverForeground,
            disabledTextColor = colors.popoverForeground.copy(alpha = 0.5f),
            disabledLeadingIconColor = colors.popoverForeground.copy(alpha = 0.5f),
            disabledTrailingIconColor = colors.popoverForeground.copy(alpha = 0.5f),
        ),
    )
}
