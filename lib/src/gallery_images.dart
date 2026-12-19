import 'dart:io';
import 'dart:typed_data';

import 'gallery_album.dart';
import 'gallery_exception.dart';
import 'gallery_image.dart';
import 'gallery_permission.dart';
import 'platform/all_gallery_images_platform.dart';

/// Reads the images in the device gallery.
///
/// ```dart
/// final gallery = GalleryImages();
///
/// if ((await gallery.requestPermission()).isAuthorized) {
///   final images = await gallery.getImages();
///   final thumbnail = await gallery.getThumbnail(images.first, width: 200, height: 200);
/// }
/// ```
///
/// ## Permissions
///
/// Reading the gallery needs the user's permission. Call [requestPermission]
/// to ask for it, and [checkPermission] to read the current state without
/// showing a dialog. Every method that reads the gallery throws a
/// [GalleryPermissionException] unless the permission is
/// [GalleryPermission.granted] or [GalleryPermission.limited].
///
/// The app must declare the permissions it needs. See the package README for
/// the Android manifest and iOS `Info.plist` entries.
///
/// [pickImages] is the exception: it uses the system photo picker and needs
/// no permission at all.
///
/// ## Errors
///
/// Every error thrown by this class is a [GalleryException].
class GalleryImages {
  /// Creates an object that reads the device gallery.
  const GalleryImages();

  /// Returns the current permission without showing a dialog.
  Future<GalleryPermission> checkPermission() =>
      AllGalleryImagesPlatform.instance.checkPermission();

  /// Asks the user for permission and returns the result.
  ///
  /// Returns immediately with the current state when access is already
  /// granted or limited. When the user has denied access before, Android
  /// shows the dialog again unless the user chose "Don't ask again", and iOS
  /// returns [GalleryPermission.denied] without showing anything. Use
  /// [openSettings] in that case.
  Future<GalleryPermission> requestPermission() =>
      AllGalleryImagesPlatform.instance.requestPermission();

  /// Lists the albums that contain at least one image, sorted by name.
  ///
  /// Throws a [GalleryPermissionException] without permission.
  Future<List<GalleryAlbum>> getAlbums() =>
      AllGalleryImagesPlatform.instance.getAlbums();

  /// Lists images, newest first.
  ///
  /// Without [album] every image on the device is returned. With [album] only
  /// the images in that album are returned.
  ///
  /// Throws a [GalleryPermissionException] without permission. With
  /// [GalleryPermission.limited] access only the images the user has allowed
  /// are returned.
  Future<List<GalleryImage>> getImages({GalleryAlbum? album}) =>
      AllGalleryImagesPlatform.instance.getImages(albumId: album?.id);

  /// Loads a thumbnail of [image] as JPEG bytes.
  ///
  /// The thumbnail keeps the image's aspect ratio and fits within
  /// [width] by [height] pixels. It is not padded or cropped, so one of the
  /// two dimensions is usually smaller than requested.
  ///
  /// Throws a [GalleryImageNotFoundException] if the image has been deleted.
  Future<Uint8List> getThumbnail(
    GalleryImage image, {
    required int width,
    required int height,
  }) async {
    if (width < 1) {
      throw ArgumentError.value(width, 'width', 'must be greater than zero');
    }
    if (height < 1) {
      throw ArgumentError.value(height, 'height', 'must be greater than zero');
    }
    return AllGalleryImagesPlatform.instance.getThumbnail(
      image.id,
      width: width,
      height: height,
    );
  }

  /// Copies the original file of [image] into the app's cache and returns it.
  ///
  /// The copy is reused on later calls. Use [clearCache] to delete the
  /// copies. Throws a [GalleryImageNotFoundException] if the image has been
  /// deleted.
  Future<File> getFile(GalleryImage image) =>
      AllGalleryImagesPlatform.instance.getFile(image.id);

  /// Opens the app's settings page, where the user can change the permission.
  Future<void> openSettings() =>
      AllGalleryImagesPlatform.instance.openSettings();

  /// Lets the user change which photos the app may see.
  ///
  /// Only does something when the permission is [GalleryPermission.limited]:
  /// it opens the system screen for selecting photos. On Android this needs
  /// Android 14 or later; on older versions the call does nothing.
  Future<void> presentLimitedLibraryPicker() =>
      AllGalleryImagesPlatform.instance.presentLimitedLibraryPicker();

  /// Deletes every file this plugin has copied into the app's cache.
  ///
  /// This covers the files returned by [getFile] and [pickImages]. It does
  /// not touch the device gallery.
  Future<void> clearCache() => AllGalleryImagesPlatform.instance.clearCache();

  /// Opens the system photo picker and returns the photos the user chose.
  ///
  /// This needs no permission on either platform. The photos are copied into
  /// the app's cache, so they stay readable after the picker closes; use
  /// [clearCache] to delete the copies. An empty list is returned when the
  /// user cancels.
  ///
  /// [maxCount] limits how many photos can be chosen. Without it the user
  /// can choose as many as the system allows.
  Future<List<File>> pickImages({int? maxCount}) async {
    if (maxCount != null && maxCount < 1) {
      throw ArgumentError.value(
        maxCount,
        'maxCount',
        'must be greater than zero',
      );
    }
    return AllGalleryImagesPlatform.instance.pickImages(maxCount: maxCount);
  }
}
