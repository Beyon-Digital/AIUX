package aiux.example

import aiux.compose.components.AIConversation
import aiux.compose.components.AIConversationMode
import aiux.elements.theme.AIE
import aiux.elements.theme.AIEType
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle

/**
 * The scripted conversation. The composer is the only thing that moves with the keyboard:
 * [AIConversation] pads its own footer for the IME, so nothing here adds IME padding.
 * There is no floating action button; Send stays where the composer puts it.
 */
@Composable
fun LiveScreen(controller: DemoController, modifier: Modifier = Modifier) {
    val snapshot by controller.store.snapshot.collectAsStateWithLifecycle()
    val readout by controller.readout.collectAsStateWithLifecycle()
    Column(modifier.fillMaxSize()) {
        HostReadout(readout)
        AIConversation(
            snapshot = snapshot,
            mode = AIConversationMode.Embedded,
            onAction = controller::onAction,
            modifier = Modifier.weight(1f),
        )
    }
}

/** One line for host actions the demo does not play itself. Its height is fixed so the stream does not jump. */
@Composable
private fun HostReadout(text: String?) {
    Text(
        text.orEmpty(),
        modifier = Modifier
            .fillMaxWidth()
            .heightIn(min = 28.dp)
            .padding(horizontal = 16.dp, vertical = 4.dp),
        color = AIE.colors.mutedForeground,
        style = AIEType.monoXs,
        maxLines = 1,
        overflow = TextOverflow.Ellipsis,
    )
}
