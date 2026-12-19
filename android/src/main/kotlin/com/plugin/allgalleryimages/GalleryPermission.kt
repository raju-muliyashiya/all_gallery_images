package com.plugin.allgalleryimages

/**
 * The app's access to the device's photo library.
 *
 * The [wireName] of each value matches the name of the matching `GalleryPermission` value in Dart.
 */
internal enum class GalleryPermission(
    val wireName: String,
) {
    NOT_DETERMINED("notDetermined"),
    RESTRICTED("restricted"),
    DENIED("denied"),
    LIMITED("limited"),
    GRANTED("granted"),
    ;

    /** Whether the gallery can be read in this state. */
    val isAuthorized: Boolean
        get() = this == GRANTED || this == LIMITED

    companion object {
        /**
         * Returns the permission that the given grant state amounts to.
         *
         * @param sdkInt the Android API level of the device.
         * @param readMediaImagesGranted `READ_MEDIA_IMAGES`, Android 13 and later.
         * @param visualUserSelectedGranted `READ_MEDIA_VISUAL_USER_SELECTED`, Android 14 and later.
         * @param readExternalStorageGranted `READ_EXTERNAL_STORAGE`, Android 12 and earlier.
         * @param requestedBefore whether the user has already been asked.
         */
        fun resolve(
            sdkInt: Int,
            readMediaImagesGranted: Boolean,
            visualUserSelectedGranted: Boolean,
            readExternalStorageGranted: Boolean,
            requestedBefore: Boolean,
        ): GalleryPermission {
            val fullAccess =
                if (sdkInt >= 33) readMediaImagesGranted else readExternalStorageGranted
            return when {
                fullAccess -> GRANTED
                sdkInt >= 34 && visualUserSelectedGranted -> LIMITED
                requestedBefore -> DENIED
                else -> NOT_DETERMINED
            }
        }
    }
}
