// Integration tests for the plugin, run on a real device or emulator:
//
//   flutter test integration_test
//
// The tests in the "with permission" group read the gallery, so they fail unless the app has the
// photo permission when they start. Grant it beforehand:
//
//   Android: adb shell pm grant com.plugin.allgalleryimages.all_gallery_images_example android.permission.READ_MEDIA_IMAGES
//
//   iOS: install the app and grant access from its permission dialog, for example by running
//        `flutter run` once and tapping "Allow Full Access". `flutter test` removes the app from
//        the simulator when it finishes, so the permission has to be granted again before the
//        next run.

import 'dart:io';
import 'dart:typed_data';

import 'package:all_gallery_images/all_gallery_images.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const GalleryImages gallery = GalleryImages();
  late GalleryPermission permission;

  setUpAll(() async {
    permission = await gallery.checkPermission();
  });

  test('checkPermission reports a known status', () {
    expect(GalleryPermission.values, contains(permission));
  });

  test('requestPermission returns a known status', () async {
    if (permission == GalleryPermission.notDetermined) {
      // The system permission dialog would open and nobody could answer it.
      // ignore: avoid_print
      print('skipped: the permission has not been granted yet');
      return;
    }
    expect(
      GalleryPermission.values,
      contains(await gallery.requestPermission()),
    );
  });

  group('with permission', () {
    setUp(() {
      expect(
        permission.isAuthorized,
        isTrue,
        reason: 'Grant the photo permission before running.',
      );
    });

    test('getAlbums returns albums sorted by name', () async {
      final List<GalleryAlbum> albums = await gallery.getAlbums();
      final List<String> names = albums
          .map((GalleryAlbum album) => album.name.toLowerCase())
          .toList();

      expect(
        names,
        orderedEquals(
          names.toList()..sort((String a, String b) => a.compareTo(b)),
        ),
      );
      for (final GalleryAlbum album in albums) {
        expect(album.id, isNotEmpty);
        expect(album.imageCount, greaterThan(0));
      }
    });

    test('getImages lists every image, newest first', () async {
      final List<GalleryImage> images = await gallery.getImages();
      if (images.isEmpty) return;

      final List<DateTime> dates = images
          .map((GalleryImage image) => image.createdAt)
          .whereType<DateTime>()
          .toList();
      expect(
        dates,
        orderedEquals(
          dates.toList()..sort((DateTime a, DateTime b) => b.compareTo(a)),
        ),
      );
      for (final GalleryImage image in images) {
        expect(image.id, isNotEmpty);
        expect(image.name, isNotEmpty);
      }
    });

    test('getImages returns only the images of an album', () async {
      final List<GalleryAlbum> albums = await gallery.getAlbums();
      final List<GalleryImage> all = await gallery.getImages();
      if (albums.isEmpty) return;

      final List<GalleryImage> images = await gallery.getImages(
        album: albums.first,
      );
      expect(images.length, lessThanOrEqualTo(albums.first.imageCount));
      expect(images.length, lessThanOrEqualTo(all.length));
    });

    test('getThumbnail returns JPEG bytes', () async {
      final List<GalleryImage> images = await gallery.getImages();
      if (images.isEmpty) return;

      final Uint8List bytes = await gallery.getThumbnail(
        images.first,
        width: 200,
        height: 200,
      );

      expect(bytes.length, greaterThan(100));
      expect(bytes.take(2), <int>[0xFF, 0xD8]);
    });

    test('getFile copies the original and clearCache removes it', () async {
      final List<GalleryImage> images = await gallery.getImages();
      if (images.isEmpty) return;

      final File file = await gallery.getFile(images.first);
      expect(await file.exists(), isTrue);
      expect(await file.length(), greaterThan(0));

      await gallery.clearCache();
      expect(await file.exists(), isFalse);
    });

    test('an image that does not exist is reported', () async {
      await expectLater(
        gallery.getFile(const GalleryImage(id: '0', name: 'missing.jpg')),
        throwsA(isA<GalleryImageNotFoundException>()),
      );
    });
  });
}
