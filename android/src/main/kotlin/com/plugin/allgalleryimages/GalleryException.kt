package com.plugin.allgalleryimages

/** The error codes sent to Dart. */
internal object ErrorCode {
    const val PERMISSION_DENIED = "PERMISSION_DENIED"
    const val PERMISSION_NOT_DECLARED = "PERMISSION_NOT_DECLARED"
    const val NOT_FOUND = "NOT_FOUND"
    const val INVALID_ARGUMENT = "INVALID_ARGUMENT"
    const val OPERATION_FAILED = "OPERATION_FAILED"
    const val NO_ACTIVITY = "NO_ACTIVITY"
    const val OPERATION_IN_PROGRESS = "OPERATION_IN_PROGRESS"
}

/** An error that is reported to Dart as a `PlatformException` with [code]. */
internal class GalleryException(
    val code: String,
    message: String,
) : Exception(message)
