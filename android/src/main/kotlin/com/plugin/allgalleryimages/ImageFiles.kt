package com.plugin.allgalleryimages

import android.content.ContentResolver
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.net.Uri
import android.provider.OpenableColumns
import androidx.exifinterface.media.ExifInterface
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.InputStream
import java.util.Locale
import java.util.UUID

/** Reads and writes the image files that the plugin works with. */
internal object ImageFiles {
    private const val FALLBACK_EXTENSION = "jpg"
    private const val JPEG_QUALITY = 85
    private val SAFE_EXTENSION = Regex("[a-z0-9]{1,10}")

    /**
     * Returns the file extension to use for a copy of an image, without the dot.
     *
     * The extension of [displayName] wins, because the bytes are copied unchanged. The subtype of
     * [mimeType] is used when the name has no usable extension.
     */
    fun extensionFor(
        mimeType: String?,
        displayName: String?,
    ): String {
        val fromName = displayName?.substringAfterLast('.', "")?.lowercase(Locale.ROOT)
        if (fromName != null && SAFE_EXTENSION.matches(fromName)) return fromName

        val subtype =
            mimeType
                ?.substringAfter('/', "")
                ?.substringBefore('+')
                ?.lowercase(Locale.ROOT)
        return when {
            subtype.isNullOrEmpty() -> FALLBACK_EXTENSION
            subtype == "jpeg" -> FALLBACK_EXTENSION
            SAFE_EXTENSION.matches(subtype) -> subtype
            else -> FALLBACK_EXTENSION
        }
    }

    /** Returns a name for a picked image that cannot collide with another copy. */
    fun pickedFileName(
        mimeType: String?,
        displayName: String?,
    ): String = "picked_${UUID.randomUUID()}.${extensionFor(mimeType, displayName)}"

    /** Copies [input] into [target], replacing whatever the file contained. */
    fun copy(
        input: InputStream,
        target: File,
    ) {
        target.parentFile?.mkdirs()
        target.outputStream().use { output -> input.copyTo(output) }
    }

    /** Encodes [bitmap] as JPEG bytes. */
    fun toJpegBytes(bitmap: Bitmap): ByteArray =
        ByteArrayOutputStream().use { output ->
            bitmap.compress(Bitmap.CompressFormat.JPEG, JPEG_QUALITY, output)
            output.toByteArray()
        }

    /**
     * Returns the largest power of two by which an image of [sourceWidth] by [sourceHeight] pixels
     * can be downscaled and still cover [width] by [height] pixels.
     */
    fun sampleSize(
        sourceWidth: Int,
        sourceHeight: Int,
        width: Int,
        height: Int,
    ): Int {
        var sample = 1
        while (sourceWidth / (sample * 2) >= width && sourceHeight / (sample * 2) >= height) {
            sample *= 2
        }
        return sample
    }

    /** Returns the rotation in degrees that the EXIF data of [input] asks for. */
    fun rotationDegrees(input: InputStream): Int = ExifInterface(input).rotationDegrees

    /** Returns [bitmap] rotated by [degrees], or the bitmap itself when there is nothing to do. */
    fun rotate(
        bitmap: Bitmap,
        degrees: Int,
    ): Bitmap {
        if (degrees == 0) return bitmap
        val matrix = Matrix().apply { postRotate(degrees.toFloat()) }
        return Bitmap
            .createBitmap(bitmap, 0, 0, bitmap.width, bitmap.height, matrix, true)
            .also { bitmap.recycle() }
    }

    /** Returns [bitmap] scaled down to fit within [width] by [height] pixels, keeping its shape. */
    fun fitWithin(
        bitmap: Bitmap,
        width: Int,
        height: Int,
    ): Bitmap {
        val scale = minOf(width.toFloat() / bitmap.width, height.toFloat() / bitmap.height)
        if (scale >= 1f) return bitmap
        return Bitmap
            .createScaledBitmap(
                bitmap,
                (bitmap.width * scale).toInt().coerceAtLeast(1),
                (bitmap.height * scale).toInt().coerceAtLeast(1),
                true,
            ).also { bitmap.recycle() }
    }

    /** Returns the options that decode an image downscaled by [sampleSize]. */
    fun decodeOptions(sampleSize: Int): BitmapFactory.Options =
        BitmapFactory.Options().apply { inSampleSize = sampleSize }

    /** Returns the value of the `_display_name` column of [uri], or `null`. */
    fun displayName(
        resolver: ContentResolver,
        uri: Uri,
    ): String? =
        resolver
            .query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
            ?.use { cursor ->
                if (cursor.moveToFirst() && !cursor.isNull(0)) cursor.getString(0) else null
            }
}
