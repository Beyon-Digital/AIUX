package aiux.elements

import aiux.elements.model.AIEAttachmentState
import aiux.elements.primitives.aieAttachmentPercent
import aiux.elements.primitives.aieAttachmentStatusText
import aiux.elements.primitives.aieClampProgress
import aiux.elements.primitives.aieFormatBytes
import aiux.elements.theme.AIESize
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

class AIESimplePrimitivesTest {

    @Test
    fun progressClampsToTheRangeAndReadsNaNAsZero() {
        assertEquals(0f, aieClampProgress(-0.5f))
        assertEquals(0.4f, aieClampProgress(0.4f))
        assertEquals(1f, aieClampProgress(1.5f))
        assertEquals(0f, aieClampProgress(Float.NaN))
    }

    @Test
    fun bytesFormatInBinaryUnits() {
        assertEquals("512 B", aieFormatBytes(512))
        assertEquals("1.5 KB", aieFormatBytes(1536))
        assertEquals("10 MB", aieFormatBytes(10L * 1024 * 1024))
        assertEquals("2.0 GB", aieFormatBytes(2L * 1024 * 1024 * 1024))
    }

    @Test
    fun attachmentProgressIsAWholePercentage() {
        assertEquals(0, aieAttachmentPercent(null))
        assertEquals(50, aieAttachmentPercent(0.5))
        assertEquals(100, aieAttachmentPercent(2.0))
        assertEquals(0, aieAttachmentPercent(-1.0))
    }

    @Test
    fun attachmentStatusTextFollowsState() {
        assertEquals("Uploading 50%", aieAttachmentStatusText(AIEAttachmentState.UPLOADING, null, 0.5, null))
        assertEquals("Processing", aieAttachmentStatusText(AIEAttachmentState.PROCESSING, null, null, null))
        assertEquals("Upload failed", aieAttachmentStatusText(AIEAttachmentState.ERROR, null, null, null))
        assertEquals("Disk full", aieAttachmentStatusText(AIEAttachmentState.ERROR, null, null, "Disk full"))
        assertEquals("1.5 KB", aieAttachmentStatusText(AIEAttachmentState.DONE, 1536L, null, null))
        assertNull(aieAttachmentStatusText(AIEAttachmentState.IDLE, null, null, null))
    }

    @Test
    fun bubbleCapsAtEightyPercentOfTheRow() {
        assertEquals(0.8f, AIESize.bubbleMaxFraction)
    }
}
