package aiux.elements.elements

import aiux.elements.foundation.AIEEventHandler
import aiux.elements.model.AIEContextData
import aiux.elements.primitives.AIEButton
import aiux.elements.primitives.AIEButtonSize
import aiux.elements.primitives.AIEButtonVariant
import aiux.elements.primitives.AIEPopover
import aiux.elements.primitives.AIEProgress
import aiux.elements.theme.AIE
import aiux.elements.theme.AIESpace
import aiux.elements.theme.AIEType
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import java.math.BigDecimal
import java.math.RoundingMode
import kotlin.math.abs
import kotlin.math.floor

// SPEC: the usage card is 256 wide on every platform.
private val ContextCardWidth: Dp = 256.dp

// Presentation: pure, no Compose.

data class AIEContextRow(val label: String, val value: String)

data class AIEContextPresentation(
    /** "N% context" for the trigger. */
    val title: String,
    /** 0 to 100. */
    val percent: Int,
    val used: String,
    val max: String,
    /** Only the rows whose data is present. Zero counts are shown. */
    val rows: List<AIEContextRow>,
)

/** Usage percentage, compact token counts and the optional detail rows. */
fun aieContextPresentation(data: AIEContextData): AIEContextPresentation {
    val ratio = if (data.maxTokens > 0) data.usedTokens.toDouble() / data.maxTokens * 100.0 else 0.0
    val percent = floor(ratio + 0.5).toInt().coerceIn(0, 100)

    val rows = buildList {
        val counts = listOf(
            "Input" to data.inputTokens,
            "Output" to data.outputTokens,
            "Reasoning" to data.reasoningTokens,
            "Cached" to data.cachedTokens,
        )
        for ((label, value) in counts) {
            if (value != null) add(AIEContextRow(label, aieCompactCount(value)))
        }
        val cost = data.costUsd
        if (cost != null && cost.isFinite()) add(AIEContextRow("Cost", aieCostLabel(cost)))
    }

    return AIEContextPresentation(
        title = "$percent% context",
        percent = percent,
        used = aieCompactCount(data.usedTokens),
        max = aieCompactCount(data.maxTokens),
        rows = rows,
    )
}

/**
 * Compact count in en-US style, one fraction digit at most, halves away from zero:
 * 999, 1K, 12.3K, 183.5K, 1M. Kept by hand because `NumberFormat` compact styles need newer
 * platform APIs than Android offers.
 */
internal fun aieCompactCount(value: Long): String {
    val sign = if (value < 0) "-" else ""
    val magnitude = abs(value).toDouble()
    if (magnitude < 1_000) return value.toString()

    val units = listOf(1_000.0 to "K", 1_000_000.0 to "M", 1_000_000_000.0 to "B", 1_000_000_000_000.0 to "T")
    // Move up a unit once rounding would show four digits, so 999.95K reads as 1M.
    val (divisor, suffix) = units.firstOrNull { (d, s) ->
        s == "T" || floor(magnitude / d * 10 + 0.5) < 10_000
    } ?: units.last()
    val tenths = floor(magnitude / divisor * 10 + 0.5).toLong()
    val whole = tenths / 10
    val fraction = tenths % 10
    return if (fraction == 0L) "$sign$whole$suffix" else "$sign$whole.$fraction$suffix"
}

/** USD with two to four fraction digits, as in `$0.0421` or `$0.50`. */
internal fun aieCostLabel(usd: Double): String {
    val sign = if (usd < 0) "-" else ""
    val text = BigDecimal.valueOf(abs(usd)).setScale(4, RoundingMode.HALF_UP).toPlainString()
    val dot = text.indexOf('.')
    var end = text.length
    while (end - dot - 1 > 2 && text[end - 1] == '0') end--
    return "$sign\$" + text.substring(0, end)
}

// Slot components.

/**
 * The outline usage button that opens a card with [content] (a ColumnScope, gap 8).
 * ```
 * AIEContext("12% context") { AIEContextContent(used = "12.3K", max = "200K", percent = 12) }
 * ```
 */
@Composable
fun AIEContext(
    title: String,
    modifier: Modifier = Modifier,
    content: @Composable ColumnScope.() -> Unit,
) {
    AIEPopover(
        trigger = { open ->
            AIEButton(onClick = open, variant = AIEButtonVariant.Outline, size = AIEButtonSize.Sm) {
                Text(title)
            }
        },
        modifier = modifier,
        width = ContextCardWidth,
        title = "Context",
        content = content,
    )
}

/** Heading, used / max, the meter and the detail rows. Place inside [AIEContext]. */
@Composable
fun ColumnScope.AIEContextContent(
    used: String,
    max: String,
    percent: Int,
    rows: List<AIEContextRow> = emptyList(),
) {
    val colors = AIE.colors
    Row(
        modifier = Modifier.fillMaxWidth(),
        horizontalArrangement = Arrangement.SpaceBetween,
    ) {
        Text(
            text = "Context",
            style = AIEType.sm.copy(fontWeight = FontWeight.Medium),
        )
        Text(
            text = "$used / $max",
            style = AIEType.sm,
            color = colors.mutedForeground,
        )
    }
    AIEProgress(value = percent / 100f, label = "Context used")
    if (rows.isNotEmpty()) {
        Column(verticalArrangement = Arrangement.spacedBy(AIESpace.s1)) {
            rows.forEach { row ->
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                ) {
                    Text(text = row.label, style = AIEType.sm, color = colors.mutedForeground)
                    Text(text = row.value, style = AIEType.sm)
                }
            }
        }
    }
}

// Data view.

/** The usage button and its card, drawn from data. Read-only, so [onEvent] is unused. */
@Composable
fun AIEContextView(
    data: AIEContextData,
    onEvent: AIEEventHandler = {},
    modifier: Modifier = Modifier,
) {
    val presentation = aieContextPresentation(data)
    AIEContext(title = presentation.title, modifier = modifier) {
        AIEContextContent(
            used = presentation.used,
            max = presentation.max,
            percent = presentation.percent,
            rows = presentation.rows,
        )
    }
}
