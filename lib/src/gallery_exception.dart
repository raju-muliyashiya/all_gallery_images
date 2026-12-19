import 'gallery_permission.dart';

/// The base class of every error thrown by [GalleryImages].
///
/// ```dart
/// try {
///   final images = await gallery.getImages();
/// } on GalleryPermissionException catch (e) {
///   // Ask the user for access.
/// } on GalleryException catch (e) {
///   // Something else went wrong.
/// }
/// ```
sealed class GalleryException implements Exception {
  /// Creates an exception with a human-readable [message].
  const GalleryException(this.message);

  /// A human-readable description of what went wrong.
  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

/// Thrown when the gallery is read without permission.
///
/// Permission is granted with [GalleryImages.requestPermission]. Call
/// [GalleryImages.checkPermission] to find out why access was refused.
final class GalleryPermissionException extends GalleryException {
  /// Creates an exception for the given [permission].
  const GalleryPermissionException(this.permission)
    : super('Access to the photo library is not granted.');

  /// The permission that was in effect.
  final GalleryPermission permission;

  @override
  String toString() =>
      'GalleryPermissionException(${permission.name}): $message';
}

/// Thrown when an image no longer exists, for example because it was deleted
/// after the gallery was listed.
final class GalleryImageNotFoundException extends GalleryException {
  /// Creates an exception for the image with the given [id].
  const GalleryImageNotFoundException(this.id)
    : super('The image no longer exists.');

  /// The [GalleryImage.id] that could not be found.
  final String id;

  @override
  String toString() => 'GalleryImageNotFoundException($id): $message';
}

/// Thrown when a platform operation fails, for example because the device is
/// out of storage.
final class GalleryOperationException extends GalleryException {
  /// Creates an exception with a platform-specific [code] and [message].
  const GalleryOperationException(this.code, String message) : super(message);

  /// A platform-specific code that identifies the failure.
  final String code;

  @override
  String toString() => 'GalleryOperationException($code): $message';
}
