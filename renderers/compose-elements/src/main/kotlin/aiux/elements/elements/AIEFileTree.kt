package aiux.elements.elements

import aiux.elements.foundation.AIEEvent
import aiux.elements.foundation.AIEEventHandler
import aiux.elements.icons.AIEIcon
import aiux.elements.icons.AIEIconName
import aiux.elements.model.AIEFileEntryKind
import aiux.elements.model.AIEFileTreeData
import aiux.elements.model.AIEFileTreeEntryData
import aiux.elements.primitives.AIECollapsibleBody
import aiux.elements.primitives.aieCollapseDurationMs
import aiux.elements.primitives.aieCollapseSpec
import aiux.elements.theme.AIE
import aiux.elements.theme.AIERadius
import aiux.elements.theme.AIESize
import aiux.elements.theme.AIESpace
import aiux.elements.theme.AIEType
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.MutableState
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.Saver
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.style.TextOverflow
import java.text.Collator

// Presentation: pure, no Compose.

/** A node in the tree. Missing parents are folders, so every node's place is its [path]. */
internal class AIEFileNode(val name: String, val path: String, var kind: AIEFileEntryKind) {
    val children: MutableList<AIEFileNode> = mutableListOf()
}

/**
 * Builds the tree from flat paths. Missing parent folders are created, a path that another entry
 * sits under is a folder, and folders sort before files, then by name in the locale's order.
 */
internal fun aieFileTree(entries: List<AIEFileTreeEntryData>): List<AIEFileNode> {
    val root = AIEFileNode("", "", AIEFileEntryKind.FOLDER)
    val nodes = hashMapOf("" to root)

    fun ensure(path: String, kind: AIEFileEntryKind): AIEFileNode {
        nodes[path]?.let { existing ->
            if (kind == AIEFileEntryKind.FOLDER) existing.kind = AIEFileEntryKind.FOLDER
            return existing
        }
        val cut = path.lastIndexOf('/')
        val parent = ensure(if (cut < 0) "" else path.substring(0, cut), AIEFileEntryKind.FOLDER)
        val node = AIEFileNode(path.substring(cut + 1), path, kind)
        parent.children += node
        nodes[path] = node
        return node
    }

    for (entry in entries) {
        val path = entry.path.split("/").filter { it.isNotEmpty() }.joinToString("/")
        if (path.isNotEmpty()) ensure(path, entry.kind)
    }
    return sortChildren(root.children, Collator.getInstance())
}

private fun sortChildren(nodes: MutableList<AIEFileNode>, collator: Collator): List<AIEFileNode> {
    nodes.sortWith(
        compareBy<AIEFileNode> { if (it.kind == AIEFileEntryKind.FOLDER) 0 else 1 }
            .thenComparator { a, b -> collator.compare(a.name, b.name) },
    )
    nodes.forEach { sortChildren(it.children, collator) }
    return nodes
}

/**
 * Whether a folder is open. The reader's toggle wins. Otherwise, with `defaultExpanded` set only
 * the listed folders are open, and without it every folder is.
 */
internal fun aieFileFolderOpen(
    path: String,
    toggles: Map<String, Boolean>,
    defaultExpanded: List<String>?,
): Boolean = toggles[path] ?: (defaultExpanded?.contains(path) ?: true)

internal fun aieFileSelectEvent(path: String): AIEEvent = AIEEvent.of("aiux.file.select", "path" to path)

// Folder toggles as a flat list of path, "1" or "0" pairs, which a saved bundle can hold.
private val FileToggleSaver = Saver<Map<String, Boolean>, Any>(
    save = { toggles ->
        ArrayList(toggles.flatMap { (path, open) -> listOf(path, if (open) "1" else "0") })
    },
    restore = { saved ->
        (saved as List<*>).map { it as String }.chunked(2).associate { it[0] to (it[1] == "1") }
    },
)

// Slot components.

/**
 * One row: a folder toggles and shows its chevron turned; a file is selectable. Indentation is
 * [depth] steps of 16 dp, and the press target is at least 48 dp tall.
 */
@Composable
fun AIEFileTreeRow(
    name: String,
    kind: AIEFileEntryKind,
    depth: Int,
    open: Boolean,
    selected: Boolean,
    onPress: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val colors = AIE.colors
    val folder = kind == AIEFileEntryKind.FOLDER
    val motion = AIE.motion
    val angle by animateFloatAsState(
        targetValue = if (open) 90f else 0f,
        animationSpec = aieCollapseSpec(aieCollapseDurationMs(open, motion)),
        label = "chevron",
    )
    val tint = if (selected) colors.accentForeground else colors.foreground
    val press = if (folder) {
        Modifier
            .clickable(role = Role.Button, onClick = onPress)
            .semantics { stateDescription = if (open) "Expanded" else "Collapsed" }
    } else {
        Modifier.selectable(selected = selected, role = Role.Button, onClick = onPress)
    }

    Row(modifier.fillMaxWidth().padding(start = AIESpace.s4 * depth)) {
        Row(
            Modifier
                .weight(1f)
                .heightIn(min = AIESpace.s12)
                .clip(RoundedCornerShape(AIERadius.md))
                .background(if (selected) colors.accent else Color.Transparent)
                .then(press)
                .padding(horizontal = AIESpace.s2),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(AIESpace.s2),
        ) {
            if (folder) {
                AIEIcon(
                    AIEIconName.ChevronRight,
                    Modifier.graphicsLayer { rotationZ = angle },
                    tint = tint,
                )
            } else {
                Spacer(Modifier.size(AIESize.icon))
            }
            AIEIcon(
                when {
                    !folder -> AIEIconName.File
                    open -> AIEIconName.FolderOpen
                    else -> AIEIconName.Folder
                },
                tint = tint,
            )
            Text(
                name,
                modifier = Modifier.weight(1f),
                color = tint,
                style = AIEType.sm,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
            )
        }
    }
}

@Composable
private fun AIEFileTreeNodes(
    nodes: List<AIEFileNode>,
    depth: Int,
    selectedPath: String?,
    isOpen: (String) -> Boolean,
    onToggle: (String, Boolean) -> Unit,
    onSelect: (String) -> Unit,
) {
    nodes.forEach { node ->
        key(node.path) {
            val folder = node.kind == AIEFileEntryKind.FOLDER
            val open = folder && isOpen(node.path)
            AIEFileTreeRow(
                name = node.name,
                kind = node.kind,
                depth = depth,
                open = open,
                selected = !folder && node.path == selectedPath,
                onPress = { if (folder) onToggle(node.path, !open) else onSelect(node.path) },
            )
            if (folder && node.children.isNotEmpty()) {
                AIECollapsibleBody(open = open, keepMounted = false) {
                    // The body stacks its children, so the rows need their own column.
                    Column(Modifier.fillMaxWidth()) {
                        AIEFileTreeNodes(node.children, depth + 1, selectedPath, isOpen, onToggle, onSelect)
                    }
                }
            }
        }
    }
}

// Data view.

/**
 * A flat list of paths as a tree. Folder toggles are kept here, so folders that appear later get
 * the default. A file press emits `aiux.file.select`.
 */
@Composable
fun AIEFileTreeView(
    data: AIEFileTreeData,
    onEvent: AIEEventHandler = {},
    modifier: Modifier = Modifier,
) {
    val roots = remember(data.entries) { aieFileTree(data.entries) }
    // Saved, so a folder keeps its state when it scrolls off screen and is composed again.
    var toggles by rememberSaveable(stateSaver = FileToggleSaver) { mutableStateOf(emptyMap<String, Boolean>()) }
    Column(modifier.fillMaxWidth()) {
        AIEFileTreeNodes(
            nodes = roots,
            depth = 0,
            selectedPath = data.selectedPath,
            isOpen = { path -> aieFileFolderOpen(path, toggles, data.defaultExpanded) },
            onToggle = { path, open -> toggles = toggles + (path to open) },
            onSelect = { path -> onEvent(aieFileSelectEvent(path)) },
        )
    }
}
