package aiux.compose

import aiux.compose.components.AIComposerToolbar
import aiux.compose.components.aiuxComposerShowsVoice
import aiux.compose.model.AIUXActions
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

class ComposerVoiceVisibilityTest {
    @Test
    fun voiceShowsOnlyWhenEnabledEmptyAndIdle() {
        val on = AIComposerToolbar()
        assertTrue(aiuxComposerShowsVoice(on, running = false, draft = ""))
    }

    @Test
    fun voiceHiddenWhenDraftHasText() {
        assertFalse(aiuxComposerShowsVoice(AIComposerToolbar(), running = false, draft = "hi"))
    }

    @Test
    fun voiceHiddenWhileRunActive() {
        assertFalse(aiuxComposerShowsVoice(AIComposerToolbar(), running = true, draft = ""))
    }

    @Test
    fun voiceHiddenWhenToolbarDisablesIt() {
        assertFalse(aiuxComposerShowsVoice(AIComposerToolbar(voice = false), running = false, draft = ""))
    }

    @Test
    fun voiceActionConstant() {
        assertEquals("aiux.composer.voice", AIUXActions.COMPOSER_VOICE)
    }
}
