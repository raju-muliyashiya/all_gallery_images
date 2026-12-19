import 'package:flutter/foundation.dart';

/// A folder or collection that groups images in the device gallery.
///
/// Albums are listed by [GalleryImages.getAlbums]. Pass one to
/// [GalleryImages.getImages] to list the images it contains.
@immutable
class GalleryAlbum {
  /// Creates a description of an album.
  const GalleryAlbum({
    required this.id,
    required this.name,
    required this.imageCount,
  });

  /// An identifier that is stable for as long as the album exists.
  ///
  /// The value is opaque and platform-specific. It can be used as a map key
  /// or a widget key, but must not be parsed.
  final String id;

  /// The name shown for the album in the device's gallery app.
  final String name;

  /// How many images the album contains.
  ///
  /// With [GalleryPermission.limited] access this counts only the images the
  /// user has allowed.
  final int imageCount;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GalleryAlbum &&
          other.id == id &&
          other.name == name &&
          other.imageCount == imageCount;

  @override
  int get hashCode => Object.hash(id, name, imageCount);

  @override
  String toString() =>
      'GalleryAlbum(id: $id, name: $name, imageCount: $imageCount)';
}
