import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../gallery_album.dart';
import '../gallery_exception.dart';
import '../gallery_image.dart';
import '../gallery_permission.dart';
import 'all_gallery_images_platform.dart';

/// An implementation of [AllGalleryImagesPlatform] that uses method channels.
class MethodChannelAllGalleryImages extends AllGalleryImagesPlatform {
  /// The channel used to talk to the native side.
  @visibleForTesting
  final MethodChannel methodChannel = const MethodChannel(
    'plugins.io/all_gallery_images',
  );

  @override
  Future<GalleryPermission> checkPermission() async =>
      GalleryPermission.values.byName(await _invoke<String>('checkPermission'));

  @override
  Future<GalleryPermission> requestPermission() async => GalleryPermission
      .values
      .byName(await _invoke<String>('requestPermission'));

  @override
  Future<List<GalleryAlbum>> getAlbums() async {
    final List<Object?> albums = await _invoke<List<Object?>>('getAlbums');
    return albums.cast<Map<Object?, Object?>>().map(_album).toList();
  }

  @override
  Future<List<GalleryImage>> getImages({String? albumId}) async {
    final List<Object?> images = await _invoke<List<Object?>>(
      'getImages',
      <String, Object?>{'albumId': albumId},
    );
    return images.cast<Map<Object?, Object?>>().map(_image).toList();
  }

  @override
  Future<Uint8List> getThumbnail(
    String id, {
    required int width,
    required int height,
  }) => _invoke<Uint8List>('getThumbnail', <String, Object?>{
    'id': id,
    'width': width,
    'height': height,
  });

  @override
  Future<File> getFile(String id) async {
    final String path = await _invoke<String>('getFile', <String, Object?>{
      'id': id,
    });
    return File(path);
  }

  @override
  Future<void> openSettings() => _invoke<void>('openSettings');

  @override
  Future<void> presentLimitedLibraryPicker() =>
      _invoke<void>('presentLimitedLibraryPicker');

  @override
  Future<void> clearCache() => _invoke<void>('clearCache');

  @override
  Future<List<File>> pickImages({int? maxCount}) async {
    final List<Object?> paths = await _invoke<List<Object?>>(
      'pickImages',
      <String, Object?>{'maxCount': maxCount},
    );
    return paths.cast<String>().map(File.new).toList();
  }

  /// Invokes [method] on the native side and translates its errors.
  Future<T> _invoke<T>(String method, [Map<String, Object?>? arguments]) async {
    try {
      return await methodChannel.invokeMethod<T>(method, arguments) as T;
    } on PlatformException catch (error) {
      throw switch (error.code) {
        'PERMISSION_DENIED' => GalleryPermissionException(
          _permission(error.message),
        ),
        'NOT_FOUND' => GalleryImageNotFoundException(error.message ?? ''),
        _ => GalleryOperationException(error.code, error.message ?? ''),
      };
    }
  }

  static GalleryPermission _permission(String? name) =>
      GalleryPermission.values
          .where((GalleryPermission permission) => permission.name == name)
          .firstOrNull ??
      GalleryPermission.denied;

  static GalleryAlbum _album(Map<Object?, Object?> map) => GalleryAlbum(
    id: map['id']! as String,
    name: map['name']! as String,
    imageCount: map['imageCount']! as int,
  );

  static GalleryImage _image(Map<Object?, Object?> map) {
    final Object? createdAt = map['createdAt'];
    return GalleryImage(
      id: map['id']! as String,
      name: map['name']! as String,
      width: map['width'] as int?,
      height: map['height'] as int?,
      createdAt: createdAt == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(createdAt as int),
      fileSize: map['fileSize'] as int?,
      mimeType: map['mimeType'] as String?,
    );
  }
}
