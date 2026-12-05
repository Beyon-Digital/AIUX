package aiux.compose.components

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.key
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import aiux.compose.AIUX
import aiux.compose.AIUXElementTheme
import aiux.compose.mapping.AIUXChatData
import aiux.compose.mapping.AIUXChatLayout
import aiux.compose.mapping.AIUXChatRow
import aiux.compose.mapping.aiuxChatData
import aiux.compose.mapping.aiuxChatLayout
import aiux.compose.model.AIUXAction
import aiux.compose.model.AIUXSnapshot
import aiux.elements.elements.AIEChatEmpty
import aiux.elements.elements.AIEChatThinking
import aiux.elements.elements.AIESuggestionView
import aiux.elements.elements.aieChatSuggestionEvent
import aiux.elements.model.AIEChatStatus
import aiux.elements.model.AIESuggestionData
import aiux.elements.scroller.AIEMessageScroller
import aiux.elements.scroller.AIEScrollPosition
import aiux.elements.theme.AIE
import aiux.elements.theme.AIESize
import aiux.elements.theme.AIESpace

/** Presentation modes (plan §14); `Sheet`/`Sidecar`/`Headless` land later. */
enum class AIConversationMode { Fullscreen, Embedded }

/**
 * The complete AI conversation surface: context bar + message stream +
 * composer, drawn with the element library. `fullscreen` wraps it in a
 * Scaffold with a title bar; `embedded` is just the stream + composer for
 * embedding inside host chrome. Give it a bounded height.
 *
 * All interaction flows upward via [onAction]; the host executes (§23).
 */
@Composable
fun AIConversation(
    snapshot: AIUXSnapshot,
    modifier: Modifier = Modifier,
    mode: AIConversationMode = AIConversationMode.Fullscreen,
    showComposer: Boolean = true,
    showContextBar: Boolean = true,
    composerToolbar: AIComposerToolbar = AIComposerToolbar.Default,
    composerPlaceholder: String = "Send a message",
    /** Text this session's composer starts with. Read once per session. */
    defaultDraft: String? = null,
    /** Whether `fullscreen` draws its title bar; turn it off under a host header. */
    showHeader: Boolean = true,
    onAction: (AIUXAction) -> Unit = {},
) {
    val data = remember(snapshot) { aiuxChatData(snapshot) }
    val layout = remember(data) { aiuxChatLayout(data) }
    AIUXElementTheme {
        val footer: @Composable () -> Unit = {
            ConversationFooter(
                snapshot.sessionId, data, layout, showComposer,
                composerToolbar, composerPlaceholder, defaultDraft, onAction,
            )
        }
        val body: @Composable (Modifier) -> Unit = { bodyModifier ->
            Column(bodyModifier) {
                if (showContextBar) {
                    AIContextBar(context = snapshot.allContext, onAction = onAction)
                }
                MessageList(snapshot, data, layout.rows, Modifier.weight(1f).fillMaxWidth(), onAction)
            }
        }
        when (mode) {
            AIConversationMode.Fullscreen ->
                FullscreenConversation(snapshot, showHeader, modifier, body, footer)
            AIConversationMode.Embedded -> Column(modifier.fillMaxSize().imePadding()) {
                CompositionLocalProvider(LocalContentColor provides AIE.colors.foreground) {
                    body(Modifier.weight(1f))
                    footer()
                }
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun FullscreenConversation(
    snapshot: AIUXSnapshot,
    showHeader: Boolean,
    modifier: Modifier,
    body: @Composable (Modifier) -> Unit,
    footer: @Composable () -> Unit,
) {
    val theme = AIUX.theme
    val foreground = AIE.colors.foreground
    Scaffold(
        modifier = modifier.fillMaxSize(),
        containerColor = AIE.colors.background,
        contentColor = foreground,
        topBar = {
            if (showHeader) TopAppBar(
                title = {
                    Text(
                        snapshot.session?.title ?: "AIUX",
                        style = theme.typography.title,
                        color = foreground,
                    )
                },
                colors = TopAppBarDefaults.topAppBarColors(
                    containerColor = AIE.colors.background,
                    titleContentColor = foreground,
                ),
            )
        },
        bottomBar = {
            CompositionLocalProvider(LocalContentColor provides foreground) {
                Box(Modifier.imePadding().navigationBarsPadding()) { footer() }
            }
        },
    ) { padding ->
        body(Modifier.padding(padding).fillMaxSize())
    }
}

/** Suggestions and the composer, in the reading column. */
@Composable
private fun ConversationFooter(
    sessionId: String,
    data: AIUXChatData,
    layout: AIUXChatLayout,
    showComposer: Boolean,
    toolbar: AIComposerToolbar,
    placeholder: String,
    defaultDraft: String?,
    onAction: (AIUXAction) -> Unit,
) {
    // Suggestions send a prompt, so they go with the composer.
    if (!showComposer) return
    Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.TopCenter) {
        Column(
            Modifier.widthIn(max = AIESize.column).fillMaxWidth(),
            verticalArrangement = Arrangement.spacedBy(AIESpace.s2),
        ) {
            AIESuggestionView(
                data = AIESuggestionData(layout.suggestions),
                onEvent = {
                    onAction(aieChatSuggestionEvent(it, data.chat.messages.lastOrNull()).toAction())
                },
                modifier = Modifier.padding(horizontal = AIESpace.s4),
            )
            // The draft belongs to one session.
            key(sessionId) {
                AIComposer(
                    running = data.chat.status == AIEChatStatus.STREAMING,
                    // Attaching is gated by the session's `files.upload` capability.
                    toolbar = toolbar.copy(attach = toolbar.attach && data.chat.input?.canAttach != false),
                    placeholder = placeholder,
                    defaultDraft = defaultDraft,
                    onAction = onAction,
                )
            }
        }
    }
}

@Composable
private fun MessageList(
    snapshot: AIUXSnapshot,
    data: AIUXChatData,
    rows: List<AIUXChatRow>,
    modifier: Modifier,
    onAction: (AIUXAction) -> Unit,
) {
    if (rows.isEmpty()) {
        Box(modifier, contentAlignment = Alignment.TopCenter) {
            AIEChatEmpty(
                title = "Start a conversation",
                description = "Send a message to begin.",
                modifier = Modifier.widthIn(max = AIESize.column),
            )
        }
        return
    }

    // Full width, so a drag in the margins of a wide screen scrolls too.
    AIEMessageScroller(
        items = rows,
        key = { it.key },
        modifier = modifier
            .padding(top = AIESpace.s2)
            .semantics { contentDescription = "conversation messages" },
        autoScroll = true,
        defaultPosition = AIEScrollPosition.LastAnchor,
        isAnchor = { it.anchor },
    ) { row ->
        Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.TopCenter) {
            val column = Modifier
                .widthIn(max = AIESize.column)
                .fillMaxWidth()
                .padding(horizontal = AIESpace.s4)
            val message = row.message
            when {
                message != null ->
                    AIUXChatMessage(message, data, snapshot, column, row.thinking, onAction)
                row.activity.isNotEmpty() ->
                    AIUXChatActivity(row.activity, data, snapshot, column, onAction)
                else -> AIEChatThinking(column)
            }
        }
    }
}
