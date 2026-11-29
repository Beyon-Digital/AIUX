package aiux.elements

import aiux.elements.model.AIEAttachmentData
import aiux.elements.model.AIEAttachmentState
import aiux.elements.primitives.aieDataUrlBytes
import aiux.elements.primitives.aieImageSampleSize
import aiux.elements.primitives.aieReadAtMost
import aiux.elements.primitives.aieThumbnailUrl
import kotlin.test.Test
import kotlin.test.assertContentEquals
import kotlin.test.assertEquals
import kotlin.test.assertNull

class AIEAttachmentImageTest {

    private fun attachment(
        url: String?,
        mediaType: String? = "image/png",
        state: AIEAttachmentState? = null,
    ) = AIEAttachmentData(id = "a", name = "scan.png", mediaType = mediaType, url = url, state = state)

    @Test
    fun localInlineAndWebImagesHaveAThumbnail() {
        listOf(
            "file:///data/user/0/app/cache/scan.png",
            "content://media/external/images/1",
            "data:image/png;base64,AAAA",
            "https://example.com/scan.png",
            "HTTP://example.com/scan.png",
        ).forEach { assertEquals(it, aieThumbnailUrl(attachment(it)), it) }
    }

    @Test
    fun othersKeepTheIcon() {
        assertNull(aieThumbnailUrl(attachment(null)))
        assertNull(aieThumbnailUrl(attachment("")))
        assertNull(aieThumbnailUrl(attachment("aiux://attachment/1")))
        assertNull(aieThumbnailUrl(attachment("/relative/scan.png")))
        assertNull(aieThumbnailUrl(attachment("javascript:alert(1)")))
        assertNull(aieThumbnailUrl(attachment("file:///a.pdf", mediaType = "application/pdf")))
        assertNull(aieThumbnailUrl(attachment("file:///a.png", mediaType = null)))
        assertNull(aieThumbnailUrl(attachment("file:///a.png", state = AIEAttachmentState.ERROR)))
    }

    @Test
    fun readsBase64DataUrls() {
        val expected = byteArrayOf(0x89.toByte(), 0x50, 0x4e, 0x47)
        assertContentEquals(expected, aieDataUrlBytes("data:image/png;base64,iVBORw=="))
        assertContentEquals(expected, aieDataUrlBytes("data:image/png;BASE64,iVBO\nRw=="))
    }

    @Test
    fun readsPercentEncodedDataUrls() {
        assertContentEquals(
            byteArrayOf(0x41, 0x20, 0x2b, 0xff.toByte()),
            aieDataUrlBytes("data:image/x-raw,A%20+%FF"),
        )
    }

    @Test
    fun unreadableDataUrlsHaveNoBytes() {
        assertNull(aieDataUrlBytes("data:image/png;base64"))
        assertNull(aieDataUrlBytes("data:image/png,%F"))
        assertNull(aieDataUrlBytes("data:image/png,%zz"))
    }

    @Test
    fun samplesDownWhileBothSidesStillCoverTheBox() {
        assertEquals(1, aieImageSampleSize(width = 96, height = 96, target = 105))
        assertEquals(1, aieImageSampleSize(width = 200, height = 4000, target = 105))
        assertEquals(2, aieImageSampleSize(width = 210, height = 400, target = 105))
        assertEquals(16, aieImageSampleSize(width = 4032, height = 3024, target = 105))
        // No box to cover: only the pixel budget applies.
        assertEquals(4, aieImageSampleSize(width = 4032, height = 3024, target = 0))
    }

    /** A long strip is small to download and far too large to decode or draw whole. */
    @Test
    fun neverDecodesMoreThanThePixelBudget() {
        assertEquals(8, aieImageSampleSize(width = 200, height = 140_000, target = 105))
        assertEquals(8, aieImageSampleSize(width = 140_000, height = 200, target = 105))
        assertEquals(16, aieImageSampleSize(width = 1, height = 10_000_000, target = 105))
    }

    @Test
    fun readsNoMoreThanTheLimit() {
        val bytes = ByteArray(20_000) { it.toByte() }
        assertContentEquals(bytes, aieReadAtMost(bytes.inputStream(), limit = 20_000))
        assertNull(aieReadAtMost(bytes.inputStream(), limit = 19_999))
    }
}
