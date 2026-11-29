package aiux.elements.primitives

import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsFocusedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.material3.ripple
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import aiux.elements.icons.AIEIcon
import aiux.elements.icons.AIEIconName
import aiux.elements.model.AIEAttachmentData
import aiux.elements.model.AIEAttachmentState
import aiux.elements.theme.AIE
import aiux.elements.theme.AIERadius
import aiux.elements.theme.AIESize
import aiux.elements.theme.AIESpace
import aiux.elements.theme.AIEType
import java.util.Locale
import kotlin.math.roundToInt

enum class AIEAttachmentSize { Default, Sm, Xs }

/**
 * A file chip. Shows an icon (for an `image/` file with a `file:`, `content:`, `data:` or web
 * URL, the picture itself once it has loaded), the name and a status line: size when done, percentage while
 * uploading, "Processing" while processing, the error text on failure. Uploading and processing
 * shimmer the name. [onClick] makes the info area a button; [onRemove] adds a remove button.
 * [vertical] stacks the icon above the text.
 * ```
 * AIEAttachment(data = file, onRemove = { remove(file.id) })
 * ```
 */
@Composable
fun AIEAttachment(
    data: AIEAttachmentData,
    modifier: Modifier = Modifier,
    size: AIEAttachmentSize = AIEAttachmentSize.Default,
    vertical: Boolean = false,
    onClick: (() -> Unit)? = null,
    onRemove: (() -> Unit)? = null,
) {
    val colors = AIE.colors
    val state = data.state ?: AIEAttachmentState.IDLE
    val busy = state == AIEAttachmentState.UPLOADING || state == AIEAttachmentState.PROCESSING
    val failed = state == AIEAttachmentState.ERROR
    val shape = RoundedCornerShape(AIERadius.lg)
    val status = aieAttachmentStatusText(state, data.sizeBytes, data.progress, data.errorText)
    val padding = when (size) {
        AIEAttachmentSize.Default -> AIESpace.s3
        AIEAttachmentSize.Sm -> AIESpace.s2
        AIEAttachmentSize.Xs -> AIESpace.s1
    }
    val gap = if (size == AIEAttachmentSize.Xs) AIESpace.s1 else AIESpace.s2
    val border = if (failed) colors.destructive else colors.border

    val interaction = remember { MutableInteractionSource() }
    val focused by interaction.collectIsFocusedAsState()
    val info = Modifier
        .then(
            if (onClick != null) {
                Modifier
                    .aieFocusRing(focused, colors.ring, AIERadius.md)
                    .clip(RoundedCornerShape(AIERadius.md))
                    .clickable(
                        interactionSource = interaction,
                        indication = ripple(),
                        role = Role.Button,
                        onClick = onClick,
                    )
            } else {
                Modifier
            },
        )

    if (vertical) {
        Column(
            modifier = modifier
                .border(1.dp, border, shape)
                .padding(padding),
            verticalArrangement = Arrangement.spacedBy(gap),
        ) {
            Column(
                modifier = info.fillMaxWidth(),
                verticalArrangement = Arrangement.spacedBy(gap),
            ) {
                AttachmentMedia(data, size, failed)
                AttachmentText(data, size, status, busy, failed, Modifier.fillMaxWidth())
            }
            if (onRemove != null) {
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.End) {
                    RemoveButton(data.name, onRemove)
                }
            }
        }
    } else {
        Row(
            modifier = modifier
                .border(1.dp, border, shape)
                .padding(padding),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(gap),
        ) {
            Row(
                modifier = info.weight(1f),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(gap),
            ) {
                AttachmentMedia(data, size, failed)
                AttachmentText(data, size, status, busy, failed, Modifier.weight(1f))
            }
            if (onRemove != null) RemoveButton(data.name, onRemove)
        }
    }
}

/**
 * Horizontal row of attachments that scrolls sideways with an edge fade.
 * ```
 * AIEAttachmentGroup { files.forEach { AIEAttachment(it) } }
 * ```
 */
@Composable
fun AIEAttachmentGroup(
    modifier: Modifier = Modifier,
    content: @Composable RowScope.() -> Unit,
) {
    val scroll = rememberScrollState()
    Row(
        modifier = modifier
            .aieHorizontalScrollFade(scroll)
            .horizontalScroll(scroll),
        horizontalArrangement = Arrangement.spacedBy(AIESpace.s2),
        verticalAlignment = Alignment.CenterVertically,
        content = content,
    )
}

@Composable
private fun AttachmentMedia(data: AIEAttachmentData, size: AIEAttachmentSize, failed: Boolean) {
    val colors = AIE.colors
    val box: Dp = when (size) {
        AIEAttachmentSize.Default -> AIESize.control
        AIEAttachmentSize.Sm -> AIESize.controlSm
        AIEAttachmentSize.Xs -> AIESize.controlXs
    }
    val icon: Dp = if (size == AIEAttachmentSize.Default) AIESize.iconLg else AIESize.icon
    val name = when {
        failed -> AIEIconName.CircleAlert
        data.mediaType?.startsWith("image/") == true -> AIEIconName.Image
        else -> AIEIconName.File
    }
    val thumbnail = rememberAIEThumbnail(
        url = aieThumbnailUrl(data),
        sizePx = with(LocalDensity.current) { box.roundToPx() },
    )
    Box(
        modifier = Modifier
            .size(box)
            .clip(RoundedCornerShape(AIERadius.md))
            .background(colors.muted),
        contentAlignment = Alignment.Center,
    ) {
        if (thumbnail != null) {
            // The name beside it describes the file.
            Image(
                bitmap = thumbnail,
                contentDescription = null,
                modifier = Modifier.fillMaxSize(),
                contentScale = ContentScale.Crop,
            )
        } else {
            AIEIcon(name = name, size = icon, tint = if (failed) colors.destructive else colors.mutedForeground)
        }
    }
}

@Composable
private fun AttachmentText(
    data: AIEAttachmentData,
    size: AIEAttachmentSize,
    status: String?,
    busy: Boolean,
    failed: Boolean,
    modifier: Modifier,
) {
    val colors = AIE.colors
    val titleStyle = if (size == AIEAttachmentSize.Xs) AIEType.xs else AIEType.sm
    Column(modifier = modifier) {
        Text(
            text = data.name,
            modifier = Modifier.aieShimmer(busy),
            style = titleStyle.copy(fontWeight = FontWeight.Medium),
            color = colors.foreground,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
        )
        if (size != AIEAttachmentSize.Xs && status != null) {
            Text(
                text = status,
                style = AIEType.xs,
                color = if (failed) colors.destructive else colors.mutedForeground,
                maxLines = 2,
                overflow = TextOverflow.Ellipsis,
            )
        }
    }
}

@Composable
private fun RemoveButton(name: String, onRemove: () -> Unit) {
    AIEButton(
        onClick = onRemove,
        variant = AIEButtonVariant.Ghost,
        size = AIEButtonSize.IconXs,
        contentDescription = "Remove $name",
    ) {
        AIEIcon(name = AIEIconName.X)
    }
}

/** Bytes as "512 B", "1.5 KB", "10 MB". Base 1024. */
internal fun aieFormatBytes(bytes: Long): String {
    if (bytes < 1024) return "${bytes.coerceAtLeast(0)} B"
    val units = listOf("KB", "MB", "GB", "TB")
    var value = bytes / 1024.0
    var index = 0
    while (value >= 1024 && index < units.lastIndex) {
        value /= 1024
        index++
    }
    val number = if (value < 10) {
        String.format(Locale.ROOT, "%.1f", value)
    } else {
        String.format(Locale.ROOT, "%.0f", value)
    }
    return "$number ${units[index]}"
}

/** 0..1 progress as a whole percentage. Null or NaN reads as 0. */
internal fun aieAttachmentPercent(progress: Double?): Int =
    if (progress == null || progress.isNaN()) 0 else (progress.coerceIn(0.0, 1.0) * 100).roundToInt()

/** Status line under the name, or null when there is nothing to say. */
internal fun aieAttachmentStatusText(
    state: AIEAttachmentState,
    sizeBytes: Long?,
    progress: Double?,
    errorText: String?,
): String? = when (state) {
    AIEAttachmentState.UPLOADING -> "Uploading ${aieAttachmentPercent(progress)}%"
    AIEAttachmentState.PROCESSING -> "Processing"
    AIEAttachmentState.ERROR -> errorText?.takeIf { it.isNotBlank() } ?: "Upload failed"
    AIEAttachmentState.DONE, AIEAttachmentState.IDLE -> sizeBytes?.let(::aieFormatBytes)
}
