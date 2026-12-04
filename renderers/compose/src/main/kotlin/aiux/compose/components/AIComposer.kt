package aiux.compose.components

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Star
import androidx.compose.material3.Icon
import androidx.compose.material3.LocalContentColor
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.TextRange
import androidx.compose.ui.text.input.TextFieldValue
import aiux.compose.AIUXElementTheme
import aiux.compose.model.AIUXAction
import aiux.compose.model.AIUXActions
import aiux.elements.elements.AIEPromptInput
import aiux.elements.elements.AIEPromptInputAttachButton
import aiux.elements.icons.AIEIcon
import aiux.elements.icons.AIEIconName
import aiux.elements.model.AIEChatStatus
import aiux.elements.primitives.AIEButton
import aiux.elements.primitives.AIEButtonSize
import aiux.elements.primitives.AIEButtonVariant
import aiux.elements.primitives.aiePerformConfirmHaptic
import aiux.elements.theme.AIE
import aiux.elements.theme.AIESize
import aiux.elements.theme.AIESpace
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonObject

/**
 * Voice-mode control visibility: the toolbar enables it, the draft is empty
 * and no run is active. Mirrors the SwiftUI composer's rule.
 */
internal fun aiuxComposerShowsVoice(toolbar: AIComposerToolbar, running: Boolean, draft: String): Boolean =
    toolbar.voice && !running && draft.isEmpty()

/** `aiux.composer.send` for a draft. This composer holds no attachments of its own. */
internal fun aiuxComposerSendAction(draft: String): AIUXAction = AIUXAction(
    AIUXActions.COMPOSER_SEND,
    buildJsonObject {
        put("text", JsonPrimitive(draft.trim()))
        put("attachmentIds", JsonArray(emptyList()))
    },
)

/** The draft a composer opens with, cursor at its end. */
internal fun aiuxStartingDraft(text: String?): TextFieldValue =
    TextFieldValue(text.orEmpty(), TextRange(text.orEmpty().length))

/**
 * Prompt composer (§23): the element prompt input with the toolbar's controls
 * — `+` attach at the start; tools, dictate and custom tools before Send,
 * which becomes Stop while a run is active. Emits actions upward only.
 *
 * [toolbar] hides built-in controls and appends custom tools — see
 * [AIComposerToolbar].
 */
@Composable
fun AIComposer(
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
    running: Boolean = false,
    placeholder: String = "Send a message",
    toolbar: AIComposerToolbar = AIComposerToolbar.Default,
    defaultDraft: String? = null,
    onAction: (AIUXAction) -> Unit = {},
) {
    // Read once: a host may store drafts from `aiux.composer.change` and pass them back.
    var draft by rememberSaveable(stateSaver = TextFieldValue.Saver) {
        mutableStateOf(aiuxStartingDraft(defaultDraft))
    }
    val canSend = enabled && !running && draft.text.isNotBlank()

    AIUXElementTheme {
        val view = LocalView.current
        AIEPromptInput(
            value = draft,
            onValueChange = { next ->
                val edited = next.text != draft.text
                draft = next
                if (edited) {
                    onAction(
                        AIUXAction(
                            AIUXActions.COMPOSER_CHANGE,
                            buildJsonObject { put("text", JsonPrimitive(next.text)) },
                        ),
                    )
                }
            },
            onSend = {
                val text = draft.text
                if (enabled && !running && text.isNotBlank()) {
                    // Cleared first, so a second press cannot send the same draft.
                    draft = TextFieldValue("")
                    aiePerformConfirmHaptic(view)
                    onAction(aiuxComposerSendAction(text))
                }
            },
            modifier = modifier
                .fillMaxWidth()
                .padding(start = AIESpace.s4, end = AIESpace.s4, bottom = AIESpace.s4),
            status = if (running) AIEChatStatus.STREAMING else AIEChatStatus.READY,
            placeholder = placeholder,
            enabled = enabled,
            canSend = canSend,
            onStop = { onAction(AIUXAction(AIUXActions.COMPOSER_CANCEL)) },
        ) {
            if (toolbar.attach) {
                AIEPromptInputAttachButton(
                    onClick = { onAction(AIUXAction(AIUXActions.COMPOSER_ATTACH)) },
                    enabled = enabled,
                )
            }
            Spacer(Modifier.weight(1f))
            if (toolbar.tools) {
                ComposerToolButton(enabled, "Composer tools", { onAction(AIUXAction(AIUXActions.COMPOSER_TOOLS)) }) {
                    AIEIcon(AIEIconName.Search)
                }
            }
            if (toolbar.dictate) {
                ComposerToolButton(enabled, "Dictate", { onAction(AIUXAction(AIUXActions.COMPOSER_DICTATE)) }) {
                    AIEIcon(AIEIconName.Mic)
                }
            }
            if (aiuxComposerShowsVoice(toolbar, running, draft.text)) {
                ComposerToolButton(enabled, "Voice mode", { onAction(AIUXAction(AIUXActions.COMPOSER_VOICE)) }) {
                    WaveformGlyph(LocalContentColor.current, Modifier.size(AIESize.icon))
                }
            }
            toolbar.extra.forEach { tool ->
                ComposerToolButton(enabled, tool.contentDescription, { onAction(AIUXAction(tool.id)) }) {
                    if (tool.icon != null) {
                        tool.icon.invoke()
                    } else {
                        ComposerGlyphCanvas(
                            glyph = tool.glyph,
                            color = AIE.colors.foreground,
                            modifier = Modifier.size(AIESize.icon),
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun ComposerToolButton(
    enabled: Boolean,
    contentDescription: String,
    onClick: () -> Unit,
    icon: @Composable () -> Unit,
) {
    AIEButton(
        onClick = onClick,
        variant = AIEButtonVariant.Ghost,
        size = AIEButtonSize.IconSm,
        enabled = enabled,
        contentDescription = contentDescription,
    ) { icon() }
}

/** Voice-mode waveform: five rounded vertical bars, distinct from the dictate mic. */
@Composable
private fun WaveformGlyph(color: Color, modifier: Modifier = Modifier) {
    Canvas(modifier = modifier) {
        val w = size.width
        val h = size.height
        val bar = w * 0.10f
        val heights = floatArrayOf(0.42f, 0.78f, 1f, 0.66f, 0.34f)
        val gap = (w - bar * heights.size) / (heights.size - 1)
        heights.forEachIndexed { i, frac ->
            val bh = h * 0.82f * frac
            drawRoundRect(
                color,
                topLeft = Offset(i * (bar + gap), (h - bh) / 2f),
                size = Size(bar, bh),
                cornerRadius = CornerRadius(bar / 2f, bar / 2f),
            )
        }
    }
}

/**
 * Stock glyph renderer for [AIComposerGlyph] — every custom tool icon is
 * drawn (material-icons-extended isn't a dependency).
 */
@Composable
internal fun ComposerGlyphCanvas(
    glyph: AIComposerGlyph,
    color: Color,
    modifier: Modifier = Modifier,
) {
    when (glyph) {
        AIComposerGlyph.Mic -> AIEIcon(AIEIconName.Mic, modifier = modifier, tint = color)
        AIComposerGlyph.Plus ->
            Icon(
                Icons.Default.Add,
                contentDescription = null,
                tint = color,
                modifier = modifier,
            )
        AIComposerGlyph.Star ->
            Icon(
                Icons.Default.Star,
                contentDescription = null,
                tint = color,
                modifier = modifier,
            )
        else -> Canvas(modifier = modifier) {
            val w = size.width
            val h = size.height
            val stroke = w * 0.09f
            when (glyph) {
                AIComposerGlyph.Sparkle -> {
                    // Four-point star: two crossed diamonds.
                    drawLine(
                        color,
                        Offset(w * 0.5f, h * 0.08f),
                        Offset(w * 0.5f, h * 0.92f),
                        strokeWidth = stroke,
                        cap = StrokeCap.Round,
                    )
                    drawLine(
                        color,
                        Offset(w * 0.08f, h * 0.5f),
                        Offset(w * 0.92f, h * 0.5f),
                        strokeWidth = stroke,
                        cap = StrokeCap.Round,
                    )
                    drawCircle(
                        color,
                        radius = w * 0.10f,
                        center = Offset(w * 0.5f, h * 0.5f),
                    )
                }
                AIComposerGlyph.Document -> {
                    drawRoundRect(
                        color,
                        topLeft = Offset(w * 0.22f, h * 0.08f),
                        size = Size(w * 0.56f, h * 0.84f),
                        cornerRadius = CornerRadius(w * 0.08f, w * 0.08f),
                        style = Stroke(width = stroke),
                    )
                    for (i in 0..2) {
                        val y = h * (0.30f + i * 0.18f)
                        drawLine(
                            color,
                            Offset(w * 0.34f, y),
                            Offset(w * 0.66f, y),
                            strokeWidth = stroke * 0.8f,
                            cap = StrokeCap.Round,
                        )
                    }
                }
                AIComposerGlyph.Photo -> {
                    drawRoundRect(
                        color,
                        topLeft = Offset(w * 0.10f, h * 0.16f),
                        size = Size(w * 0.80f, h * 0.68f),
                        cornerRadius = CornerRadius(w * 0.10f, w * 0.10f),
                        style = Stroke(width = stroke),
                    )
                    drawCircle(
                        color,
                        radius = w * 0.08f,
                        center = Offset(w * 0.34f, h * 0.38f),
                    )
                    drawLine(
                        color,
                        Offset(w * 0.16f, h * 0.78f),
                        Offset(w * 0.44f, h * 0.50f),
                        strokeWidth = stroke,
                        cap = StrokeCap.Round,
                    )
                    drawLine(
                        color,
                        Offset(w * 0.44f, h * 0.50f),
                        Offset(w * 0.62f, h * 0.66f),
                        strokeWidth = stroke,
                        cap = StrokeCap.Round,
                    )
                    drawLine(
                        color,
                        Offset(w * 0.62f, h * 0.66f),
                        Offset(w * 0.86f, h * 0.46f),
                        strokeWidth = stroke,
                        cap = StrokeCap.Round,
                    )
                }
                AIComposerGlyph.Gear -> {
                    val c = Offset(w * 0.5f, h * 0.5f)
                    drawCircle(color, radius = w * 0.16f, center = c, style = Stroke(width = stroke))
                    for (i in 0 until 8) {
                        val a = Math.toRadians(i * 45.0)
                        drawLine(
                            color,
                            Offset(c.x + kotlin.math.cos(a).toFloat() * w * 0.26f, c.y + kotlin.math.sin(a).toFloat() * w * 0.26f),
                            Offset(c.x + kotlin.math.cos(a).toFloat() * w * 0.44f, c.y + kotlin.math.sin(a).toFloat() * w * 0.44f),
                            strokeWidth = stroke,
                            cap = StrokeCap.Round,
                        )
                    }
                }
                AIComposerGlyph.Globe -> {
                    val c = Offset(w * 0.5f, h * 0.5f)
                    drawCircle(color, radius = w * 0.40f, center = c, style = Stroke(width = stroke))
                    drawOval(
                        color,
                        topLeft = Offset(w * 0.32f, h * 0.10f),
                        size = Size(w * 0.36f, h * 0.80f),
                        style = Stroke(width = stroke * 0.8f),
                    )
                    drawLine(
                        color,
                        Offset(w * 0.12f, h * 0.5f),
                        Offset(w * 0.88f, h * 0.5f),
                        strokeWidth = stroke * 0.8f,
                    )
                }
                AIComposerGlyph.Search -> {
                    val lensR = w * 0.30f
                    val lensC = Offset(w * 0.42f, h * 0.42f)
                    drawCircle(color, radius = lensR, center = lensC, style = Stroke(width = stroke))
                    drawLine(
                        color,
                        Offset(lensC.x + lensR * 0.72f, lensC.y + lensR * 0.72f),
                        Offset(w * 0.90f, h * 0.90f),
                        strokeWidth = stroke,
                        cap = StrokeCap.Round,
                    )
                }
                else -> {}
            }
        }
    }
}
