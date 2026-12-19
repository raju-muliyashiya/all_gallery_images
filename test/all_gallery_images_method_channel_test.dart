import 'dart:io';

import 'package:all_gallery_images/all_gallery_images.dart';
import 'package:all_gallery_images/src/platform/all_gallery_images_method_channel.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const MethodChannel channel = MethodChannel('plugins.io/all_gallery_images');
  final MethodChannelAllGalleryImages platform =
      MethodChannelAllGalleryImages();
  final List<MethodCall> calls = <MethodCall>[];

  /// What the fake native side answers with. May throw a [PlatformException].
  Object? Function(MethodCall call) respond = (_) => null;

  setUp(() {
    calls.clear();
    respond = (_) => null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
          calls.add(call);
          return respond(call);
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  group('permissions', () {
    test('checkPermission maps the native status name', () async {
      respond = (_) => 'notDetermined';

      expect(await platform.checkPermission(), GalleryPermission.notDetermined);
      expect(calls.single, isMethodCall('checkPermission', arguments: null));
    });

    test('requestPermission maps the native status name', () async {
      respond = (_) => 'granted';

      expect(await platform.requestPermission(), GalleryPermission.granted);
      expect(calls.single, isMethodCall('requestPermission', arguments: null));
    });
  });

  group('getAlbums', () {
    test('maps every album', () async {
      respond = (_) => <Object?>[
        <Object?, Object?>{'id': '1', 'name': 'Camera', 'imageCount': 12},
        <Object?, Object?>{'id': '2', 'name': 'Screenshots', 'imageCount': 3},
      ];

      expect(await platform.getAlbums(), <GalleryAlbum>[
        const GalleryAlbum(id: '1', name: 'Camera', imageCount: 12),
        const GalleryAlbum(id: '2', name: 'Screenshots', imageCount: 3),
      ]);
      expect(calls.single, isMethodCall('getAlbums', arguments: null));
    });

    test('returns an empty list when there are no albums', () async {
      respond = (_) => <Object?>[];

      expect(await platform.getAlbums(), isEmpty);
    });
  });

  group('getImages', () {
    test(
      'maps every image, converting the creation date from milliseconds',
      () async {
        respond = (_) => <Object?>[
          <Object?, Object?>{
            'id': '10',
            'name': 'IMG_0001.jpg',
            'width': 4032,
            'height': 3024,
            'createdAt': 1700000000000,
            'fileSize': 2048000,
            'mimeType': 'image/jpeg',
          },
          <Object?, Object?>{
            'id': '11',
            'name': 'IMG_0002.png',
            'width': null,
            'height': null,
            'createdAt': null,
            'fileSize': null,
            'mimeType': null,
          },
        ];

        expect(await platform.getImages(), <GalleryImage>[
          GalleryImage(
            id: '10',
            name: 'IMG_0001.jpg',
            width: 4032,
            height: 3024,
            createdAt: DateTime.fromMillisecondsSinceEpoch(1700000000000),
            fileSize: 2048000,
            mimeType: 'image/jpeg',
          ),
          const GalleryImage(id: '11', name: 'IMG_0002.png'),
        ]);
      },
    );

    test('sends no album id when none is given', () async {
      respond = (_) => <Object?>[];

      await platform.getImages();

      expect(
        calls.single,
        isMethodCall(
          'getImages',
          arguments: <String, Object?>{'albumId': null},
        ),
      );
    });

    test('sends the album id when one is given', () async {
      respond = (_) => <Object?>[];

      await platform.getImages(albumId: '42');

      expect(
        calls.single,
        isMethodCall(
          'getImages',
          arguments: <String, Object?>{'albumId': '42'},
        ),
      );
    });
  });

  group('getThumbnail', () {
    test('sends the id and size and returns the bytes', () async {
      respond = (_) => Uint8List.fromList(<int>[1, 2, 3]);

      final Uint8List bytes = await platform.getThumbnail(
        '10',
        width: 120,
        height: 80,
      );

      expect(bytes, Uint8List.fromList(<int>[1, 2, 3]));
      expect(
        calls.single,
        isMethodCall(
          'getThumbnail',
          arguments: <String, Object?>{'id': '10', 'width': 120, 'height': 80},
        ),
      );
    });
  });

  group('getFile', () {
    test('returns the native path as a file', () async {
      respond = (_) => '/data/cache/all_gallery_images/10.jpg';

      final File file = await platform.getFile('10');

      expect(file.path, '/data/cache/all_gallery_images/10.jpg');
      expect(
        calls.single,
        isMethodCall('getFile', arguments: <String, Object?>{'id': '10'}),
      );
    });
  });

  group('pickImages', () {
    test('sends the maximum count and returns the paths as files', () async {
      respond = (_) => <Object?>['/cache/a.jpg', '/cache/b.heic'];

      final List<File> files = await platform.pickImages(maxCount: 2);

      expect(files.map((File file) => file.path), <String>[
        '/cache/a.jpg',
        '/cache/b.heic',
      ]);
      expect(
        calls.single,
        isMethodCall('pickImages', arguments: <String, Object?>{'maxCount': 2}),
      );
    });

    test('sends no maximum count when none is given', () async {
      respond = (_) => <Object?>[];

      expect(await platform.pickImages(), isEmpty);
      expect(
        calls.single,
        isMethodCall(
          'pickImages',
          arguments: <String, Object?>{'maxCount': null},
        ),
      );
    });
  });

  group('void methods', () {
    test('openSettings is invoked', () async {
      await platform.openSettings();

      expect(calls.single, isMethodCall('openSettings', arguments: null));
    });

    test('presentLimitedLibraryPicker is invoked', () async {
      await platform.presentLimitedLibraryPicker();

      expect(
        calls.single,
        isMethodCall('presentLimitedLibraryPicker', arguments: null),
      );
    });

    test('clearCache is invoked', () async {
      await platform.clearCache();

      expect(calls.single, isMethodCall('clearCache', arguments: null));
    });
  });

  group('errors', () {
    test('a denied permission becomes a GalleryPermissionException', () async {
      respond = (_) => throw PlatformException(
        code: 'PERMISSION_DENIED',
        message: 'limited',
      );

      await expectLater(
        platform.getImages(),
        throwsA(
          isA<GalleryPermissionException>().having(
            (GalleryPermissionException e) => e.permission,
            'permission',
            GalleryPermission.limited,
          ),
        ),
      );
    });

    test('a missing image becomes a GalleryImageNotFoundException', () async {
      respond = (_) =>
          throw PlatformException(code: 'NOT_FOUND', message: '10');

      await expectLater(
        platform.getFile('10'),
        throwsA(
          isA<GalleryImageNotFoundException>().having(
            (GalleryImageNotFoundException e) => e.id,
            'id',
            '10',
          ),
        ),
      );
    });

    test(
      'any other native failure becomes a GalleryOperationException',
      () async {
        respond = (_) =>
            throw PlatformException(code: 'IO_ERROR', message: 'disk full');

        await expectLater(
          platform.getThumbnail('10', width: 10, height: 10),
          throwsA(
            isA<GalleryOperationException>()
                .having(
                  (GalleryOperationException e) => e.code,
                  'code',
                  'IO_ERROR',
                )
                .having(
                  (GalleryOperationException e) => e.message,
                  'message',
                  'disk full',
                ),
          ),
        );
      },
    );
  });
}
