package com.plugin.allgalleryimages

import android.Manifest
import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.provider.Settings
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

/** Reads the images in the device gallery and opens the system photo picker. */
class AllGalleryImagesPlugin :
    FlutterPlugin,
    MethodChannel.MethodCallHandler,
    ActivityAware,
    PluginRegistry.RequestPermissionsResultListener,
    PluginRegistry.ActivityResultListener {
    private var channel: MethodChannel? = null
    private var context: Context? = null
    private var activity: Activity? = null
    private var activityBinding: ActivityPluginBinding? = null
    private var worker: ExecutorService? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var pendingPickerResult: MethodChannel.Result? = null

    // region Engine and activity lifecycle

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        worker = Executors.newSingleThreadExecutor()
        channel =
            MethodChannel(binding.binaryMessenger, CHANNEL_NAME).apply {
                setMethodCallHandler(this@AllGalleryImagesPlugin)
            }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel?.setMethodCallHandler(null)
        channel = null
        worker?.shutdown()
        worker = null
        context = null
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activityBinding = binding
        activity = binding.activity
        binding.addRequestPermissionsResultListener(this)
        binding.addActivityResultListener(this)
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        onAttachedToActivity(binding)
    }

    override fun onDetachedFromActivityForConfigChanges() {
        // A permission dialog or the photo picker can outlive a configuration change, so the
        // pending results are kept until the activity is reattached.
        detachFromActivity()
    }

    override fun onDetachedFromActivity() {
        detachFromActivity()
        failPending(pendingPermissionResult, "The activity was destroyed before the user answered.")
        failPending(pendingPickerResult, "The activity was destroyed before the user chose photos.")
        pendingPermissionResult = null
        pendingPickerResult = null
    }

    private fun detachFromActivity() {
        activityBinding?.removeRequestPermissionsResultListener(this)
        activityBinding?.removeActivityResultListener(this)
        activityBinding = null
        activity = null
    }

    private fun failPending(
        result: MethodChannel.Result?,
        message: String,
    ) {
        result?.error(ErrorCode.NO_ACTIVITY, message, null)
    }

    // endregion

    // region Method channel

    override fun onMethodCall(
        call: MethodCall,
        result: MethodChannel.Result,
    ) {
        when (call.method) {
            "checkPermission" -> {
                val context = context
                result.success(if (context == null) GalleryPermission.DENIED.wireName else currentPermission(context).wireName)
            }
            "requestPermission" -> requestPermission(result)
            "getAlbums" -> read(result) { gallery -> gallery.getAlbums() }
            "getImages" -> read(result) { gallery -> gallery.getImages(call.argument<String>("albumId")) }
            "getThumbnail" -> {
                val id = call.argument<String>("id")?.toLongOrNull()
                val width = call.argument<Number>("width")?.toInt()
                val height = call.argument<Number>("height")?.toInt()
                if (id == null || width == null || height == null || width < 1 || height < 1) {
                    result.error(
                        ErrorCode.INVALID_ARGUMENT,
                        "getThumbnail needs an id, a width and a height greater than zero.",
                        null,
                    )
                } else {
                    read(result) { gallery -> gallery.getThumbnail(id, width, height) }
                }
            }
            "getFile" -> {
                val id = call.argument<String>("id")?.toLongOrNull()
                if (id == null) {
                    result.error(ErrorCode.INVALID_ARGUMENT, "getFile needs an id.", null)
                } else {
                    read(result) { gallery -> gallery.getFile(id) }
                }
            }
            "openSettings" -> openSettings(result)
            "presentLimitedLibraryPicker" -> presentLimitedLibraryPicker(result)
            "clearCache" -> inBackground(result) { gallery().clearCache(); null }
            "pickImages" -> pickImages(call.argument<Number>("maxCount")?.toInt(), result)
            else -> result.notImplemented()
        }
    }

    /** Runs [task] on the worker thread and reports its outcome on the main thread. */
    private fun <T> inBackground(
        result: MethodChannel.Result,
        task: () -> T,
    ) {
        val worker = worker
        if (worker == null || worker.isShutdown) {
            result.error(ErrorCode.OPERATION_FAILED, "The plugin is not attached to an engine.", null)
            return
        }
        worker.execute {
            try {
                val value = task()
                mainHandler.post { result.success(value) }
            } catch (error: GalleryException) {
                mainHandler.post { result.error(error.code, error.message, null) }
            } catch (error: SecurityException) {
                mainHandler.post { result.error(ErrorCode.PERMISSION_DENIED, GalleryPermission.DENIED.wireName, null) }
            } catch (error: Exception) {
                val message = error.message ?: error.javaClass.simpleName
                mainHandler.post { result.error(ErrorCode.OPERATION_FAILED, message, null) }
            }
        }
    }

    /** Runs [task] if the app may read the gallery, and reports why it may not. */
    private fun <T> read(
        result: MethodChannel.Result,
        task: (MediaStoreGallery) -> T,
    ) {
        val context = context
        if (context == null) {
            result.error(ErrorCode.OPERATION_FAILED, "The plugin is not attached to an engine.", null)
            return
        }
        val missing = missingPermission(context)
        if (missing != null) {
            result.error(ErrorCode.PERMISSION_NOT_DECLARED, missing, null)
            return
        }
        val permission = currentPermission(context)
        if (!permission.isAuthorized) {
            result.error(ErrorCode.PERMISSION_DENIED, permission.wireName, null)
            return
        }
        inBackground(result) { task(MediaStoreGallery(context)) }
    }

    private fun gallery(): MediaStoreGallery {
        val context = context
        checkNotNull(context) { "The plugin is not attached to an engine." }
        return MediaStoreGallery(context)
    }

    // endregion

    // region Permissions

    private fun requestPermission(result: MethodChannel.Result) {
        val activity = activity ?: return result.noActivity()
        val context = context ?: return result.notAttached()
        val missing = missingPermission(context)
        if (missing != null) {
            result.error(ErrorCode.PERMISSION_NOT_DECLARED, missing, null)
            return
        }

        val current = currentPermission(context)
        if (current.isAuthorized) {
            result.success(current.wireName)
            return
        }
        if (pendingPermissionResult != null) {
            result.error(ErrorCode.OPERATION_IN_PROGRESS, "A permission request is already in progress.", null)
            return
        }

        context
            .getSharedPreferences(PREFERENCES_NAME, Context.MODE_PRIVATE)
            .edit()
            .putBoolean(KEY_PERMISSION_REQUESTED, true)
            .apply()
        pendingPermissionResult = result
        activity.requestPermissions(requiredPermissions(), PERMISSION_REQUEST_CODE)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ): Boolean {
        if (requestCode != PERMISSION_REQUEST_CODE) return false
        val result = pendingPermissionResult ?: return false
        pendingPermissionResult = null
        val context = context
        result.success(if (context == null) GalleryPermission.DENIED.wireName else currentPermission(context).wireName)
        return true
    }

    private fun currentPermission(context: Context): GalleryPermission =
        GalleryPermission.resolve(
            sdkInt = Build.VERSION.SDK_INT,
            readMediaImagesGranted = context.isGranted(Manifest.permission.READ_MEDIA_IMAGES),
            visualUserSelectedGranted = context.isGranted(Manifest.permission.READ_MEDIA_VISUAL_USER_SELECTED),
            readExternalStorageGranted = context.isGranted(Manifest.permission.READ_EXTERNAL_STORAGE),
            requestedBefore =
                context
                    .getSharedPreferences(PREFERENCES_NAME, Context.MODE_PRIVATE)
                    .getBoolean(KEY_PERMISSION_REQUESTED, false),
        )

    private fun Context.isGranted(permission: String): Boolean = checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED

    private fun requiredPermissions(): Array<String> =
        when {
            Build.VERSION.SDK_INT >= 34 ->
                arrayOf(Manifest.permission.READ_MEDIA_IMAGES, Manifest.permission.READ_MEDIA_VISUAL_USER_SELECTED)
            Build.VERSION.SDK_INT >= 33 -> arrayOf(Manifest.permission.READ_MEDIA_IMAGES)
            else -> arrayOf(Manifest.permission.READ_EXTERNAL_STORAGE)
        }

    /** Returns the permission the app must declare on this device, or `null` when it does. */
    private fun missingPermission(context: Context): String? {
        val required =
            if (Build.VERSION.SDK_INT >= 33) {
                Manifest.permission.READ_MEDIA_IMAGES
            } else {
                Manifest.permission.READ_EXTERNAL_STORAGE
            }
        val packageManager = context.packageManager
        val declared =
            try {
                val info =
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        packageManager.getPackageInfo(
                            context.packageName,
                            PackageManager.PackageInfoFlags.of(PackageManager.GET_PERMISSIONS.toLong()),
                        )
                    } else {
                        @Suppress("DEPRECATION")
                        packageManager.getPackageInfo(context.packageName, PackageManager.GET_PERMISSIONS)
                    }
                info.requestedPermissions?.toSet().orEmpty()
            } catch (error: PackageManager.NameNotFoundException) {
                emptySet()
            }
        return required.takeUnless { it in declared }
    }

    // endregion

    // region System screens

    private fun openSettings(result: MethodChannel.Result) {
        val activity = activity ?: return result.noActivity()
        val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", activity.packageName, null))
        try {
            activity.startActivity(intent)
            result.success(null)
        } catch (error: ActivityNotFoundException) {
            result.error(ErrorCode.OPERATION_FAILED, "This device has no app settings screen.", null)
        }
    }

    private fun presentLimitedLibraryPicker(result: MethodChannel.Result) {
        val activity = activity ?: return result.noActivity()
        val context = context ?: return result.notAttached()
        if (Build.VERSION.SDK_INT < 34 || currentPermission(context) != GalleryPermission.LIMITED) {
            result.success(null)
            return
        }
        if (pendingPermissionResult != null) {
            result.error(ErrorCode.OPERATION_IN_PROGRESS, "A permission request is already in progress.", null)
            return
        }
        // Asking again makes the system show the dialog for choosing photos, which is how Android
        // lets the user change a limited selection.
        pendingPermissionResult = result
        activity.requestPermissions(requiredPermissions(), PERMISSION_REQUEST_CODE)
    }

    private fun pickImages(
        maxCount: Int?,
        result: MethodChannel.Result,
    ) {
        val activity = activity ?: return result.noActivity()
        if (maxCount != null && maxCount < 1) {
            result.error(ErrorCode.INVALID_ARGUMENT, "maxCount must be greater than zero.", null)
            return
        }
        if (pendingPickerResult != null) {
            result.error(ErrorCode.OPERATION_IN_PROGRESS, "The photo picker is already open.", null)
            return
        }
        try {
            pendingPickerResult = result
            activity.startActivityForResult(photoPickerIntent(activity, maxCount), PICK_IMAGES_REQUEST_CODE)
        } catch (error: ActivityNotFoundException) {
            pendingPickerResult = null
            result.error(ErrorCode.OPERATION_FAILED, "This device has no app that can pick images.", null)
        }
    }

    /** Returns an intent for the system photo picker, or for the file picker on older devices. */
    private fun photoPickerIntent(
        activity: Activity,
        maxCount: Int?,
    ): Intent {
        val picker = Intent(MediaStore.ACTION_PICK_IMAGES)
        val hasPhotoPicker =
            Build.VERSION.SDK_INT >= 33 && picker.resolveActivity(activity.packageManager) != null
        if (!hasPhotoPicker) {
            return Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                addCategory(Intent.CATEGORY_OPENABLE)
                type = "image/*"
                putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true)
            }
        }
        if (maxCount != null && Build.VERSION.SDK_INT >= 34) {
            picker.putExtra(MediaStore.EXTRA_PICK_IMAGES_MAX, maxCount)
        }
        return picker
    }

    override fun onActivityResult(
        requestCode: Int,
        resultCode: Int,
        data: Intent?,
    ): Boolean {
        if (requestCode != PICK_IMAGES_REQUEST_CODE) return false
        val result = pendingPickerResult ?: return false
        pendingPickerResult = null
        val uris = if (resultCode == Activity.RESULT_OK && data != null) data.uris() else emptyList()
        inBackground(result) { uris.map { uri -> gallery().copyPicked(uri) } }
        return true
    }

    private fun Intent.uris(): List<Uri> {
        val clipData = clipData
        if (clipData != null) {
            return (0 until clipData.itemCount).map { index -> clipData.getItemAt(index).uri }
        }
        return listOfNotNull(data)
    }

    // endregion

    private fun MethodChannel.Result.noActivity() {
        error(ErrorCode.NO_ACTIVITY, "The plugin is not attached to an activity.", null)
    }

    private fun MethodChannel.Result.notAttached() {
        error(ErrorCode.OPERATION_FAILED, "The plugin is not attached to an engine.", null)
    }

    private companion object {
        const val CHANNEL_NAME = "plugins.io/all_gallery_images"
        const val PERMISSION_REQUEST_CODE = 101
        const val PICK_IMAGES_REQUEST_CODE = 102
        const val PREFERENCES_NAME = "all_gallery_images"
        const val KEY_PERMISSION_REQUESTED = "permission_requested"
    }
}
