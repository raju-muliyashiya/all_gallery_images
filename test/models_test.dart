import 'package:all_gallery_images/all_gallery_images.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('GalleryPermission', () {
    test('granted and limited allow access', () {
      expect(GalleryPermission.granted.isAuthorized, isTrue);
      expect(GalleryPermission.limited.isAuthorized, isTrue);
    });

    test('every other status denies access', () {
      expect(GalleryPermission.notDetermined.isAuthorized, isFalse);
      expect(GalleryPermission.denied.isAuthorized, isFalse);
      expect(GalleryPermission.restricted.isAuthorized, isFalse);
    });
  });

  group('GalleryImage', () {
    const image = GalleryImage(
      id: '10',
      name: 'IMG_0001.jpg',
      width: 4032,
      height: 3024,
      fileSize: 2048000,
      mimeType: 'image/jpeg',
    );

    test('optional fields default to null', () {
      const GalleryImage minimal = GalleryImage(id: '1', name: 'a.jpg');

      expect(minimal.width, isNull);
      expect(minimal.height, isNull);
      expect(minimal.createdAt, isNull);
      expect(minimal.fileSize, isNull);
      expect(minimal.mimeType, isNull);
    });

    test('two images with the same values are equal', () {
      final DateTime createdAt = DateTime(2026, 12, 19, 10, 30);
      final GalleryImage a = GalleryImage(
        id: '1',
        name: 'a.jpg',
        createdAt: createdAt,
      );
      final GalleryImage b = GalleryImage(
        id: '1',
        name: 'a.jpg',
        createdAt: createdAt,
      );

      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });

    test('images that differ in any field are not equal', () {
      expect(
        image,
        isNot(
          const GalleryImage(
            id: '11',
            name: 'IMG_0001.jpg',
            width: 4032,
            height: 3024,
            fileSize: 2048000,
            mimeType: 'image/jpeg',
          ),
        ),
      );
      expect(
        image,
        isNot(
          const GalleryImage(
            id: '10',
            name: 'IMG_0002.jpg',
            width: 4032,
            height: 3024,
            fileSize: 2048000,
            mimeType: 'image/jpeg',
          ),
        ),
      );
      expect(
        image,
        isNot(
          const GalleryImage(
            id: '10',
            name: 'IMG_0001.jpg',
            width: 100,
            height: 3024,
            fileSize: 2048000,
            mimeType: 'image/jpeg',
          ),
        ),
      );
      expect(
        image,
        isNot(
          const GalleryImage(
            id: '10',
            name: 'IMG_0001.jpg',
            width: 4032,
            height: 100,
            fileSize: 2048000,
            mimeType: 'image/jpeg',
          ),
        ),
      );
      expect(
        image,
        isNot(
          const GalleryImage(
            id: '10',
            name: 'IMG_0001.jpg',
            width: 4032,
            height: 3024,
            fileSize: 1,
            mimeType: 'image/jpeg',
          ),
        ),
      );
      expect(
        image,
        isNot(
          const GalleryImage(
            id: '10',
            name: 'IMG_0001.jpg',
            width: 4032,
            height: 3024,
            fileSize: 2048000,
            mimeType: 'image/png',
          ),
        ),
      );
      expect(
        image,
        isNot(
          GalleryImage(
            id: '10',
            name: 'IMG_0001.jpg',
            width: 4032,
            height: 3024,
            createdAt: DateTime(2026),
            fileSize: 2048000,
            mimeType: 'image/jpeg',
          ),
        ),
      );
    });

    test('toString names the class and the id', () {
      expect(image.toString(), contains('GalleryImage'));
      expect(image.toString(), contains('10'));
    });
  });

  group('GalleryAlbum', () {
    test('two albums with the same values are equal', () {
      const GalleryAlbum a = GalleryAlbum(
        id: '1',
        name: 'Camera',
        imageCount: 12,
      );
      const GalleryAlbum b = GalleryAlbum(
        id: '1',
        name: 'Camera',
        imageCount: 12,
      );

      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });

    test('albums that differ in any field are not equal', () {
      const GalleryAlbum album = GalleryAlbum(
        id: '1',
        name: 'Camera',
        imageCount: 12,
      );

      expect(
        album,
        isNot(const GalleryAlbum(id: '2', name: 'Camera', imageCount: 12)),
      );
      expect(
        album,
        isNot(const GalleryAlbum(id: '1', name: 'Screenshots', imageCount: 12)),
      );
      expect(
        album,
        isNot(const GalleryAlbum(id: '1', name: 'Camera', imageCount: 13)),
      );
    });

    test('toString names the class and the album name', () {
      const GalleryAlbum album = GalleryAlbum(
        id: '1',
        name: 'Camera',
        imageCount: 12,
      );

      expect(album.toString(), contains('GalleryAlbum'));
      expect(album.toString(), contains('Camera'));
    });
  });

  group('exceptions', () {
    test('every exception is a GalleryException', () {
      expect(
        const GalleryPermissionException(GalleryPermission.denied),
        isA<GalleryException>(),
      );
      expect(const GalleryImageNotFoundException('1'), isA<GalleryException>());
      expect(
        const GalleryOperationException('IO_ERROR', 'disk full'),
        isA<GalleryException>(),
      );
    });

    test('GalleryPermissionException keeps the permission', () {
      const GalleryPermissionException exception = GalleryPermissionException(
        GalleryPermission.restricted,
      );

      expect(exception.permission, GalleryPermission.restricted);
      expect(exception.toString(), contains('restricted'));
    });

    test('GalleryImageNotFoundException keeps the id', () {
      const GalleryImageNotFoundException exception =
          GalleryImageNotFoundException('10');

      expect(exception.id, '10');
      expect(exception.toString(), contains('10'));
    });

    test('GalleryOperationException keeps the code and message', () {
      const GalleryOperationException exception = GalleryOperationException(
        'IO_ERROR',
        'disk full',
      );

      expect(exception.code, 'IO_ERROR');
      expect(exception.message, 'disk full');
      expect(exception.toString(), contains('IO_ERROR'));
      expect(exception.toString(), contains('disk full'));
    });
  });
}
