import 'package:flutter/foundation.dart';

/// A single image in the device gallery.
///
/// An image is described by its metadata only. Use
/// [GalleryImages.getThumbnail] or [GalleryImages.getFile] to load its
/// contents.
@immutable
class GalleryImage {
  /// Creates a description of an image.
  const GalleryImage({
    required this.id,
    required this.name,
    this.width,
    this.height,
    this.createdAt,
    this.fileSize,
    this.mimeType,
  });

  /// An identifier that is stable for as long as the image exists.
  ///
  /// The value is opaque and platform-specific. It can be used as a map key
  /// or a widget key, but must not be parsed.
  final String id;

  /// The file name of the image, including its extension.
  final String name;

  /// The width in pixels, or `null` if the platform does not report it.
  final int? width;

  /// The height in pixels, or `null` if the platform does not report it.
  final int? height;

  /// When the image was taken or added to the library, in the device's local
  /// time zone, or `null` if the platform does not report it.
  final DateTime? createdAt;

  /// The size of the original file in bytes.
  ///
  /// Only reported on Android; always `null` on iOS.
  final int? fileSize;

  /// The MIME type of the original file, such as `image/jpeg`, or `null` if
  /// the platform does not report it.
  final String? mimeType;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GalleryImage &&
          other.id == id &&
          other.name == name &&
          other.width == width &&
          other.height == height &&
          other.createdAt == createdAt &&
          other.fileSize == fileSize &&
          other.mimeType == mimeType;

  @override
  int get hashCode =>
      Object.hash(id, name, width, height, createdAt, fileSize, mimeType);

  @override
  String toString() =>
      'GalleryImage(id: $id, name: $name, width: $width, height: $height, '
      'createdAt: $createdAt, fileSize: $fileSize, mimeType: $mimeType)';
}
