package aiux.elements.primitives

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.media.ExifInterface
import android.net.Uri
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.platform.LocalContext
import aiux.elements.model.AIEAttachmentData
import aiux.elements.model.AIEAttachmentState
import java.io.ByteArrayOutputStream
import java.io.InputStream
import java.net.HttpURLConnection
import java.net.URL
import kotlin.io.encoding.Base64
import kotlin.io.encoding.ExperimentalEncodingApi
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/** A web image over this many bytes keeps the icon. */
private const val MAX_REMOTE_BYTES = 10 * 1024 * 1024
private const val TIMEOUT_MS = 10_000

/** About 4 MB once decoded, far under what a canvas can draw. */
private const val MAX_DECODED_PIXELS = 1_000_000L

private val THUMBNAIL_SCHEMES = setOf("file", "content", "data", "http", "https")

/** The URL to draw a thumbnail from, or null when the attachment shows an icon. */
internal fun aieThumbnailUrl(data: AIEAttachmentData): String? {
    if (data.state == AIEAttachmentState.ERROR) return null
    if (data.mediaType?.startsWith("image/") != true) return null
    return data.url?.takeIf { it.substringBefore(':', "").lowercase() in THUMBNAIL_SCHEMES }
}

/**
 * The picture at [url] for a square of [sizePx], decoded off the main thread.
 * Null while it loads and when it cannot be read.
 */
@Composable
internal fun rememberAIEThumbnail(url: String?, sizePx: Int): ImageBitmap? {
    val context = LocalContext.current.applicationContext
    var image by remember(url, sizePx) { mutableStateOf<ImageBitmap?>(null) }
    LaunchedEffect(url, sizePx) {
        if (url == null) return@LaunchedEffect
        image = withContext(Dispatchers.IO) {
            // Also catches OutOfMemoryError: the icon stays.
            runCatching { decodeThumbnail(context, url, sizePx)?.asImageBitmap() }.getOrNull()
        }
    }
    return image
}

private fun decodeThumbnail(context: Context, url: String, sizePx: Int): Bitmap? {
    val scheme = url.substringBefore(':').lowercase()
    val open: () -> InputStream? = when (scheme) {
        "file", "content" -> {
            val uri = Uri.parse(url)
            // The resolver matches schemes by case.
            val normalized = uri.buildUpon().scheme(scheme).build()
            ({ context.contentResolver.openInputStream(normalized) })
        }
        else -> {
            // Read once: the bytes are decoded in several passes.
            val bytes = if (scheme == "data") aieDataUrlBytes(url) else download(url)
            if (bytes == null) return null
            ({ bytes.inputStream() })
        }
    }

    val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
    open()?.use { BitmapFactory.decodeStream(it, null, bounds) }
    if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null

    val options = BitmapFactory.Options().apply {
        inSampleSize = aieImageSampleSize(bounds.outWidth, bounds.outHeight, sizePx)
    }
    val bitmap = open()?.use { BitmapFactory.decodeStream(it, null, options) } ?: return null
    // Camera pictures are often stored sideways, with the turn in their metadata.
    val orientation = runCatching {
        open()?.use {
            ExifInterface(it).getAttributeInt(
                ExifInterface.TAG_ORIENTATION,
                ExifInterface.ORIENTATION_NORMAL,
            )
        }
    }.getOrNull()
    return orient(bitmap, orientation ?: ExifInterface.ORIENTATION_NORMAL)
}

private fun orient(bitmap: Bitmap, orientation: Int): Bitmap {
    val matrix = Matrix()
    when (orientation) {
        ExifInterface.ORIENTATION_FLIP_HORIZONTAL -> matrix.postScale(-1f, 1f)
        ExifInterface.ORIENTATION_ROTATE_180 -> matrix.postRotate(180f)
        ExifInterface.ORIENTATION_FLIP_VERTICAL -> matrix.postScale(1f, -1f)
        ExifInterface.ORIENTATION_TRANSPOSE -> {
            matrix.postRotate(90f)
            matrix.postScale(-1f, 1f)
        }
        ExifInterface.ORIENTATION_ROTATE_90 -> matrix.postRotate(90f)
        ExifInterface.ORIENTATION_TRANSVERSE -> {
            matrix.postRotate(-90f)
            matrix.postScale(-1f, 1f)
        }
        ExifInterface.ORIENTATION_ROTATE_270 -> matrix.postRotate(-90f)
        else -> return bitmap
    }
    return Bitmap.createBitmap(bitmap, 0, 0, bitmap.width, bitmap.height, matrix, true)
}

private fun download(url: String): ByteArray? {
    val connection = URL(url).openConnection() as HttpURLConnection
    return try {
        connection.connectTimeout = TIMEOUT_MS
        connection.readTimeout = TIMEOUT_MS
        if (connection.responseCode !in 200..299) return null
        connection.inputStream.use { aieReadAtMost(it, MAX_REMOTE_BYTES) }
    } finally {
        connection.disconnect()
    }
}

/** All of [input], or null when it holds more than [limit] bytes. */
internal fun aieReadAtMost(input: InputStream, limit: Int): ByteArray? {
    val output = ByteArrayOutputStream()
    val buffer = ByteArray(8 * 1024)
    while (true) {
        val count = input.read(buffer)
        if (count < 0) return output.toByteArray()
        if (output.size() + count > limit) return null
        output.write(buffer, 0, count)
    }
}

/** The payload of a `data:` URL, base64 or percent-encoded; null when malformed. */
@OptIn(ExperimentalEncodingApi::class)
internal fun aieDataUrlBytes(url: String): ByteArray? {
    val comma = url.indexOf(',')
    if (comma < 0) return null
    val payload = url.substring(comma + 1)
    return runCatching {
        if (url.substring(0, comma).endsWith(";base64", ignoreCase = true)) {
            // The MIME decoder skips line breaks.
            Base64.Mime.decode(payload)
        } else {
            percentDecode(payload)
        }
    }.getOrNull()
}

private fun percentDecode(text: String): ByteArray {
    val bytes = text.encodeToByteArray()
    val output = ByteArrayOutputStream(bytes.size)
    var index = 0
    while (index < bytes.size) {
        if (bytes[index] == '%'.code.toByte()) {
            require(index + 2 < bytes.size) { "Truncated escape" }
            output.write(String(bytes, index + 1, 2, Charsets.US_ASCII).toInt(16))
            index += 3
        } else {
            output.write(bytes[index].toInt())
            index++
        }
    }
    return output.toByteArray()
}

/**
 * The power-of-two `inSampleSize` for a thumbnail: as large as keeps both sides
 * at least [target] pixels, so a cropped thumbnail is never scaled up, and
 * larger still where that would decode more than [MAX_DECODED_PIXELS].
 */
internal fun aieImageSampleSize(width: Int, height: Int, target: Int): Int {
    var sample = 1
    if (target > 0) {
        while (width / (sample * 2) >= target && height / (sample * 2) >= target) sample *= 2
    }
    // A very long, thin image keeps one side small while the other stays huge.
    while (sampledSide(width, sample) * sampledSide(height, sample) > MAX_DECODED_PIXELS) {
        sample *= 2
    }
    return sample
}

/** A side after sampling, rounded up. */
private fun sampledSide(side: Int, sample: Int): Long = (side.toLong() + sample - 1) / sample
