package aiux.elements.elements

import aiux.elements.foundation.AIEEvent
import aiux.elements.foundation.AIEEventHandler
import aiux.elements.icons.AIEIconName
import aiux.elements.model.AIECheckpointData
import aiux.elements.primitives.AIEButton
import aiux.elements.primitives.AIEButtonSize
import aiux.elements.primitives.AIEButtonVariant
import aiux.elements.primitives.AIEMarker
import aiux.elements.primitives.AIEMarkerVariant
import aiux.elements.primitives.AIETooltip
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.key
import androidx.compose.ui.Modifier

// Presentation: pure.

/** Restore emits the checkpoint id. */
internal fun aieCheckpointRestoreEvent(data: AIECheckpointData): AIEEvent =
    AIEEvent.of("aiux.checkpoint.restore", "checkpointId" to data.id)

// Slot components.

/**
 * A separator line marking a saved point, with a Restore action after the label.
 * ```
 * AIECheckpoint("Before refactoring the auth module", onRestore = restore)
 * ```
 */
@Composable
fun AIECheckpoint(
    label: String,
    modifier: Modifier = Modifier,
    onRestore: () -> Unit = {},
) {
    AIEMarker(
        text = label,
        modifier = modifier,
        variant = AIEMarkerVariant.Separator,
        icon = AIEIconName.Bookmark,
        trailing = {
            AIETooltip("Restore to this point") {
                AIEButton(
                    onClick = onRestore,
                    variant = AIEButtonVariant.Outline,
                    size = AIEButtonSize.Xs,
                ) { Text("Restore") }
            }
        },
    )
}

// Data view.

/** A checkpoint drawn from data. Restore emits `aiux.checkpoint.restore`. */
@Composable
fun AIECheckpointView(
    data: AIECheckpointData,
    onEvent: AIEEventHandler = {},
    modifier: Modifier = Modifier,
) {
    key(data.id) {
        AIECheckpoint(
            label = data.label,
            modifier = modifier,
            onRestore = { onEvent(aieCheckpointRestoreEvent(data)) },
        )
    }
}
