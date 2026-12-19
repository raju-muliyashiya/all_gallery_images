import 'dart:io';
import 'dart:typed_data';

import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import '../gallery_album.dart';
import '../gallery_image.dart';
import '../gallery_permission.dart';
import 'all_gallery_images_method_channel.dart';

/// The interface every platform implementation of `all_gallery_images` must
/// implement.
///
/// Platform implementations should extend this class rather than implement it
/// as `all_gallery_images` does not consider newly added methods to be
/// breaking changes. Extending this class (using `extends`) ensures that the
/// subclass will get the default implementation, while platform
/// implementations that `implements` this interface will be broken by newly
/// added [AllGalleryImagesPlatform] methods.
abstract class AllGalleryImagesPlatform extends PlatformInterface {
  /// Constructs an [AllGalleryImagesPlatform].
  AllGalleryImagesPlatform() : super(token: _token);

  static final Object _token = Object();

  static AllGalleryImagesPlatform _instance = MethodChannelAllGalleryImages();

  /// The default instance of [AllGalleryImagesPlatform] to use.
  ///
  /// Defaults to [MethodChannelAllGalleryImages].
  static AllGalleryImagesPlatform get instance => _instance;

  /// Platform-specific implementations should set this with their own
  /// platform-specific class that extends [AllGalleryImagesPlatform] when
  /// they register themselves.
  static set instance(AllGalleryImagesPlatform instance) {
    PlatformInterface.verifyToken(instance, _token);
    _instance = instance;
  }

  /// Returns the current permission without showing a dialog.
  Future<GalleryPermission> checkPermission() {
    throw UnimplementedError('checkPermission() has not been implemented.');
  }

  /// Asks the user for permission and returns the result.
  Future<GalleryPermission> requestPermission() {
    throw UnimplementedError('requestPermission() has not been implemented.');
  }

  /// Lists the albums that contain at least one image, sorted by name.
  Future<List<GalleryAlbum>> getAlbums() {
    throw UnimplementedError('getAlbums() has not been implemented.');
  }

  /// Lists the images with the given [albumId], or every image when it is
  /// `null`, newest first.
  Future<List<GalleryImage>> getImages({String? albumId}) {
    throw UnimplementedError('getImages() has not been implemented.');
  }

  /// Loads a JPEG thumbnail of the image with the given [id].
  Future<Uint8List> getThumbnail(
    String id, {
    required int width,
    required int height,
  }) {
    throw UnimplementedError('getThumbnail() has not been implemented.');
  }

  /// Copies the original file of the image with the given [id] into the
  /// app's cache and returns it.
  Future<File> getFile(String id) {
    throw UnimplementedError('getFile() has not been implemented.');
  }

  /// Opens the app's settings page.
  Future<void> openSettings() {
    throw UnimplementedError('openSettings() has not been implemented.');
  }

  /// Opens the system screen for selecting which photos the app may see.
  Future<void> presentLimitedLibraryPicker() {
    throw UnimplementedError(
      'presentLimitedLibraryPicker() has not been implemented.',
    );
  }

  /// Deletes every file this plugin has copied into the app's cache.
  Future<void> clearCache() {
    throw UnimplementedError('clearCache() has not been implemented.');
  }

  /// Opens the system photo picker and returns the photos the user chose.
  Future<List<File>> pickImages({int? maxCount}) {
    throw UnimplementedError('pickImages() has not been implemented.');
  }
}
