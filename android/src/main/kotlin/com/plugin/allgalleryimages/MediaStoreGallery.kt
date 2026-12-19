package com.plugin.allgalleryimages

import android.content.ContentUris
import android.content.Context
import android.database.Cursor
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.os.Build
import android.provider.MediaStore
import android.util.Size
import java.io.File
import java.io.FileNotFoundException
import java.io.InputStream

/** Reads the images in the device gallery through `MediaStore`. */
internal class MediaStoreGallery(
    private val context: Context,
) {
    private val resolver get() = context.contentResolver

    /** The directory in the app's cache that holds the copies made by this plugin. */
    val cacheDirectory: File get() = File(context.cacheDir, CACHE_DIRECTORY)

    /** Returns every image, newest first, or only the images of the album with [albumId]. */
    fun getImages(albumId: String?): List<Map<String, Any?>> = queryImages(albumId).map { it.toMap() }

    /** Returns the albums that contain at least one image, sorted by name. */
    fun getAlbums(): List<Map<String, Any?>> {
        val albums = linkedMapOf<String, MutableMap<String, Any>>()
        for (row in queryImages(albumId = null)) {
            val id = row.bucketId ?: continue
            val album = albums.getOrPut(id) {
                mutableMapOf("id" to id, "name" to (row.bucketName ?: ""), "imageCount" to 0)
            }
            album["imageCount"] = (album.getValue("imageCount") as Int) + 1
        }
        return albums.values.sortedWith(
            compareBy(String.CASE_INSENSITIVE_ORDER) { album -> album.getValue("name") as String },
        )
    }

    /** Returns a JPEG thumbnail of the image with [id] that fits within [width] by [height]. */
    fun getThumbnail(
        id: Long,
        width: Int,
        height: Int,
    ): ByteArray {
        val uri = contentUri(id)
        val bitmap =
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    resolver.loadThumbnail(uri, Size(width, height), null)
                } else {
                    decodeThumbnail(uri, width, height)
                }
            } catch (error: FileNotFoundException) {
                throw notFound(id, error)
            }
        return try {
            ImageFiles.toJpegBytes(bitmap)
        } finally {
            bitmap.recycle()
        }
    }

    /** Copies the original file of the image with [id] into the cache and returns its path. */
    fun getFile(id: Long): String {
        val uri = contentUri(id)
        val extension = ImageFiles.extensionFor(resolver.getType(uri), ImageFiles.displayName(resolver, uri))
        val target = File(cacheDirectory, "$id.$extension")
        if (target.length() > 0) return target.absolutePath
        open(uri, id.toString()).use { input -> ImageFiles.copy(input, target) }
        return target.absolutePath
    }

    /** Copies the image at [uri], chosen in the photo picker, into the cache. */
    fun copyPicked(uri: Uri): String {
        val name = ImageFiles.pickedFileName(resolver.getType(uri), ImageFiles.displayName(resolver, uri))
        val target = File(cacheDirectory, name)
        open(uri, uri.toString()).use { input -> ImageFiles.copy(input, target) }
        return target.absolutePath
    }

    /** Deletes every copy this plugin has made. */
    fun clearCache() {
        cacheDirectory.deleteRecursively()
    }

    private val collection: Uri
        get() =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                MediaStore.Images.Media.getContentUri(MediaStore.VOLUME_EXTERNAL)
            } else {
                MediaStore.Images.Media.EXTERNAL_CONTENT_URI
            }

    private fun contentUri(id: Long): Uri = ContentUris.withAppendedId(collection, id)

    private fun open(
        uri: Uri,
        id: String,
    ): InputStream =
        try {
            resolver.openInputStream(uri) ?: throw GalleryException(ErrorCode.NOT_FOUND, id)
        } catch (error: FileNotFoundException) {
            throw notFound(id, error)
        }

    /** Decodes a thumbnail without `ContentResolver.loadThumbnail`, which needs Android 10. */
    private fun decodeThumbnail(
        uri: Uri,
        width: Int,
        height: Int,
    ): Bitmap {
        val id = uri.lastPathSegment.orEmpty()
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        open(uri, id).use { input -> BitmapFactory.decodeStream(input, null, bounds) }
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) {
            throw GalleryException(ErrorCode.OPERATION_FAILED, "The file is not an image.")
        }

        val options = ImageFiles.decodeOptions(
            ImageFiles.sampleSize(bounds.outWidth, bounds.outHeight, width, height),
        )
        val decoded =
            open(uri, id).use { input -> BitmapFactory.decodeStream(input, null, options) }
                ?: throw GalleryException(ErrorCode.OPERATION_FAILED, "The image could not be decoded.")
        val rotation = open(uri, id).use { input -> ImageFiles.rotationDegrees(input) }
        return ImageFiles.fitWithin(ImageFiles.rotate(decoded, rotation), width, height)
    }

    private fun queryImages(albumId: String?): List<ImageRow> {
        val selection = if (albumId == null) null else "${MediaStore.Images.Media.BUCKET_ID} = ?"
        val selectionArgs = if (albumId == null) null else arrayOf(albumId)
        val cursor =
            resolver.query(collection, PROJECTION, selection, selectionArgs, SORT_ORDER)
                ?: throw GalleryException(ErrorCode.OPERATION_FAILED, "The gallery could not be read.")

        return cursor.use {
            val idColumn = it.getColumnIndex(MediaStore.Images.Media._ID)
            val nameColumn = it.getColumnIndex(MediaStore.Images.Media.DISPLAY_NAME)
            val widthColumn = it.getColumnIndex(MediaStore.Images.Media.WIDTH)
            val heightColumn = it.getColumnIndex(MediaStore.Images.Media.HEIGHT)
            val sizeColumn = it.getColumnIndex(MediaStore.Images.Media.SIZE)
            val mimeTypeColumn = it.getColumnIndex(MediaStore.Images.Media.MIME_TYPE)
            val dateTakenColumn = it.getColumnIndex(MediaStore.Images.Media.DATE_TAKEN)
            val dateAddedColumn = it.getColumnIndex(MediaStore.Images.Media.DATE_ADDED)
            val bucketIdColumn = it.getColumnIndex(MediaStore.Images.Media.BUCKET_ID)
            val bucketNameColumn = it.getColumnIndex(MediaStore.Images.Media.BUCKET_DISPLAY_NAME)

            buildList {
                while (it.moveToNext()) {
                    add(
                        ImageRow(
                            id = it.getLong(idColumn),
                            name = it.stringOrNull(nameColumn) ?: "",
                            width = it.intOrNull(widthColumn),
                            height = it.intOrNull(heightColumn),
                            fileSize = it.longOrNull(sizeColumn),
                            mimeType = it.stringOrNull(mimeTypeColumn),
                            createdAt = it.longOrNull(dateTakenColumn)
                                ?: it.longOrNull(dateAddedColumn)?.times(1000),
                            bucketId = it.stringOrNull(bucketIdColumn),
                            bucketName = it.stringOrNull(bucketNameColumn),
                        ),
                    )
                }
            }
        }
    }

    private fun notFound(
        id: Any,
        cause: Throwable,
    ) = GalleryException(ErrorCode.NOT_FOUND, id.toString()).apply { initCause(cause) }

    private data class ImageRow(
        val id: Long,
        val name: String,
        val width: Int?,
        val height: Int?,
        val fileSize: Long?,
        val mimeType: String?,
        val createdAt: Long?,
        val bucketId: String?,
        val bucketName: String?,
    ) {
        fun toMap(): Map<String, Any?> =
            mapOf(
                "id" to id.toString(),
                "name" to name,
                "width" to width,
                "height" to height,
                "createdAt" to createdAt,
                "fileSize" to fileSize,
                "mimeType" to mimeType,
            )
    }

    private companion object {
        const val CACHE_DIRECTORY = "all_gallery_images"

        val PROJECTION =
            arrayOf(
                MediaStore.Images.Media._ID,
                MediaStore.Images.Media.DISPLAY_NAME,
                MediaStore.Images.Media.WIDTH,
                MediaStore.Images.Media.HEIGHT,
                MediaStore.Images.Media.SIZE,
                MediaStore.Images.Media.MIME_TYPE,
                MediaStore.Images.Media.DATE_TAKEN,
                MediaStore.Images.Media.DATE_ADDED,
                MediaStore.Images.Media.BUCKET_ID,
                MediaStore.Images.Media.BUCKET_DISPLAY_NAME,
            )

        /** Images without a capture date fall back to the date they were added. */
        const val SORT_ORDER =
            "COALESCE(${MediaStore.Images.Media.DATE_TAKEN}, ${MediaStore.Images.Media.DATE_ADDED} * 1000) DESC, " +
                "${MediaStore.Images.Media._ID} DESC"
    }
}

private fun Cursor.intOrNull(index: Int): Int? = if (index < 0 || isNull(index)) null else getInt(index)

private fun Cursor.longOrNull(index: Int): Long? = if (index < 0 || isNull(index)) null else getLong(index)

private fun Cursor.stringOrNull(index: Int): String? = if (index < 0 || isNull(index)) null else getString(index)
