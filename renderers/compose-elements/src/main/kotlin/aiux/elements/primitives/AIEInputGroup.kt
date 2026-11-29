package aiux.elements.primitives

import android.annotation.SuppressLint
import android.os.Build
import android.view.HapticFeedbackConstants
import android.view.KeyCharacterMap
import android.view.View
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsFocusedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.input.key.KeyEventType
import androidx.compose.ui.input.key.isShiftPressed
import androidx.compose.ui.input.key.key
import androidx.compose.ui.input.key.onPreviewKeyEvent
import androidx.compose.ui.input.key.type
import androidx.compose.ui.text.TextRange
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.ui.unit.dp
import aiux.elements.theme.AIE
import aiux.elements.theme.AIERadius
import aiux.elements.theme.AIESpace
import aiux.elements.theme.AIEType
import android.view.KeyEvent as AndroidKeyEvent

/** What the input group does with a key event. */
enum class AIEKeyAction {
    /** Leave the event to the text field and the IME. */
    PassThrough,
    Submit,
    InsertNewline,

    /** Swallow the event: a held Enter must not submit again or add lines. */
    Consume,
}

/**
 * The Enter-key rule. Hardware Enter submits and Shift+Enter inserts a newline. Nothing is
 * intercepted while the IME is composing, or for software keyboards (their return key adds a line).
 */
fun aieEnterKeyAction(
    isEnter: Boolean,
    isKeyDown: Boolean,
    shift: Boolean,
    composing: Boolean,
    softKeyboard: Boolean,
    repeat: Boolean = false,
): AIEKeyAction = when {
    !isEnter || !isKeyDown || composing || softKeyboard -> AIEKeyAction.PassThrough
    shift -> AIEKeyAction.InsertNewline
    repeat -> AIEKeyAction.Consume
    else -> AIEKeyAction.Submit
}

/** True for key events synthesised by an on-screen keyboard. */
fun aieIsSoftKeyboardEvent(flags: Int, deviceId: Int): Boolean =
    flags and AndroidKeyEvent.FLAG_SOFT_KEYBOARD != 0 || deviceId == KeyCharacterMap.VIRTUAL_KEYBOARD

/** Replaces the selection with a newline and puts the cursor after it. */
fun aieInsertNewline(value: TextFieldValue): TextFieldValue {
    val start = value.selection.min
    return value.copy(
        text = value.text.replaceRange(start, value.selection.max, "\n"),
        selection = TextRange(start + 1),
        composition = null,
    )
}

/** `CONFIRM` exists from API 30; older releases get a context click. */
@SuppressLint("InlinedApi")
fun aieConfirmHapticConstant(sdk: Int): Int =
    if (sdk >= Build.VERSION_CODES.R) HapticFeedbackConstants.CONFIRM else HapticFeedbackConstants.CONTEXT_CLICK

/**
 * Confirmation haptic (send, approve). Respects the system haptics setting.
 * `val view = LocalView.current; aiePerformConfirmHaptic(view)`
 */
fun aiePerformConfirmHaptic(view: View): Boolean =
    view.performHapticFeedback(aieConfirmHapticConstant(Build.VERSION.SDK_INT))

/**
 * The container's border; while focused it is the ring. The ring sits inside the edge, as on
 * SwiftUI: the composer fills its host view, which would clip a ring drawn outside.
 */
internal fun aieInputGroupBorder(focused: Boolean, input: Color, ring: Color): BorderStroke =
    if (focused) BorderStroke(2.dp, ring) else BorderStroke(1.dp, input)

/**
 * Bordered container with an auto-growing text area and optional addons above and below it.
 * The caller owns the draft and decides whether [onSubmit] may send. Apply keyboard insets
 * (`imePadding`) outside.
 *
 * ```
 * AIEInputGroup(draft, { draft = it }, onSubmit = send, placeholder = "Send a message") {
 *     Spacer(Modifier.weight(1f))
 *     AIEButton(onClick = send, size = AIEButtonSize.IconSm, contentDescription = "Send") {
 *         AIEIcon(AIEIconName.ArrowUp)
 *     }
 * }
 * ```
 * @param maxLines the text area grows to this many lines, then scrolls.
 * @param blockStart content above the text area, for example attachments.
 * @param blockEnd the bar below the text area.
 */
@Composable
fun AIEInputGroup(
    value: TextFieldValue,
    onValueChange: (TextFieldValue) -> Unit,
    onSubmit: () -> Unit,
    modifier: Modifier = Modifier,
    placeholder: String = "",
    enabled: Boolean = true,
    maxLines: Int = 6,
    blockStart: (@Composable () -> Unit)? = null,
    blockEnd: (@Composable RowScope.() -> Unit)? = null,
) {
    val colors = AIE.colors
    val shape = RoundedCornerShape(AIERadius.lg)
    val interaction = remember { MutableInteractionSource() }
    val focused by interaction.collectIsFocusedAsState()

    CompositionLocalProvider(LocalContentColor provides colors.foreground) {
        Column(
            modifier
                .fillMaxWidth()
                .clip(shape)
                .background(colors.background)
                .border(aieInputGroupBorder(focused, colors.input, colors.ring), shape),
        ) {
            if (blockStart != null) {
                Box(Modifier.fillMaxWidth().padding(start = AIESpace.s3, top = AIESpace.s3, end = AIESpace.s3)) {
                    blockStart()
                }
            }
            BasicTextField(
                value = value,
                onValueChange = onValueChange,
                modifier = Modifier
                    .fillMaxWidth()
                    .alpha(if (enabled) 1f else 0.5f)
                    .onPreviewKeyEvent { event ->
                        val native = event.nativeKeyEvent
                        val action = aieEnterKeyAction(
                            isEnter = event.key == Key.Enter || event.key == Key.NumPadEnter,
                            isKeyDown = event.type == KeyEventType.KeyDown,
                            shift = event.isShiftPressed,
                            composing = value.composition != null,
                            softKeyboard = aieIsSoftKeyboardEvent(native.flags, native.deviceId),
                            repeat = native.repeatCount > 0,
                        )
                        when (action) {
                            AIEKeyAction.Submit -> onSubmit()
                            AIEKeyAction.InsertNewline -> onValueChange(aieInsertNewline(value))
                            AIEKeyAction.Consume, AIEKeyAction.PassThrough -> Unit
                        }
                        action != AIEKeyAction.PassThrough
                    },
                enabled = enabled,
                textStyle = AIEType.base.copy(color = colors.foreground),
                maxLines = maxLines.coerceAtLeast(1),
                interactionSource = interaction,
                cursorBrush = SolidColor(colors.foreground),
                decorationBox = { field ->
                    // Padding sits inside the decoration so the whole area focuses the field.
                    Box(
                        Modifier.heightIn(min = AIESpace.s12).padding(AIESpace.s3),
                        contentAlignment = Alignment.CenterStart,
                    ) {
                        if (value.text.isEmpty()) {
                            Text(placeholder, color = colors.mutedForeground, style = AIEType.base)
                        }
                        field()
                    }
                },
            )
            if (blockEnd != null) {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(start = AIESpace.s2, end = AIESpace.s2, bottom = AIESpace.s2),
                    horizontalArrangement = Arrangement.spacedBy(AIESpace.s1),
                    verticalAlignment = Alignment.CenterVertically,
                    content = blockEnd,
                )
            }
        }
    }
}
