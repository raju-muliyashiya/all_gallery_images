import 'dart:io';
import 'dart:typed_data';

import 'package:all_gallery_images/all_gallery_images.dart';
import 'package:all_gallery_images/src/platform/all_gallery_images_method_channel.dart';
import 'package:all_gallery_images/src/platform/all_gallery_images_platform.dart';
import 'package:flutter_test/flutter_test.dart';

/// A platform implementation that records calls and returns canned values.
class FakeAllGalleryImagesPlatform extends AllGalleryImagesPlatform {
  final List<String> calls = <String>[];
  final List<Object?> arguments = <Object?>[];

  GalleryPermission permission = GalleryPermission.granted;
  List<GalleryAlbum> albums = <GalleryAlbum>[];
  List<GalleryImage> images = <GalleryImage>[];
  Uint8List thumbnail = Uint8List(0);
  String filePath = '/cache/image.jpg';
  List<String> pickedPaths = <String>[];

  @override
  Future<GalleryPermission> checkPermission() async {
    calls.add('checkPermission');
    return permission;
  }

  @override
  Future<GalleryPermission> requestPermission() async {
    calls.add('requestPermission');
    return permission;
  }

  @override
  Future<List<GalleryAlbum>> getAlbums() async {
    calls.add('getAlbums');
    return albums;
  }

  @override
  Future<List<GalleryImage>> getImages({String? albumId}) async {
    calls.add('getImages');
    arguments.add(albumId);
    return images;
  }

  @override
  Future<Uint8List> getThumbnail(
    String id, {
    required int width,
    required int height,
  }) async {
    calls.add('getThumbnail');
    arguments.add(<String, Object?>{
      'id': id,
      'width': width,
      'height': height,
    });
    return thumbnail;
  }

  @override
  Future<File> getFile(String id) async {
    calls.add('getFile');
    arguments.add(id);
    return File(filePath);
  }

  @override
  Future<void> openSettings() async {
    calls.add('openSettings');
  }

  @override
  Future<void> presentLimitedLibraryPicker() async {
    calls.add('presentLimitedLibraryPicker');
  }

  @override
  Future<void> clearCache() async {
    calls.add('clearCache');
  }

  @override
  Future<List<File>> pickImages({int? maxCount}) async {
    calls.add('pickImages');
    arguments.add(maxCount);
    return pickedPaths.map(File.new).toList();
  }
}

void main() {
  final AllGalleryImagesPlatform defaultPlatform =
      AllGalleryImagesPlatform.instance;

  late FakeAllGalleryImagesPlatform platform;
  late GalleryImages gallery;

  setUp(() {
    platform = FakeAllGalleryImagesPlatform();
    AllGalleryImagesPlatform.instance = platform;
    gallery = const GalleryImages();
  });

  test('checkPermission returns the permission from the platform', () async {
    platform.permission = GalleryPermission.limited;

    expect(await gallery.checkPermission(), GalleryPermission.limited);
    expect(platform.calls, <String>['checkPermission']);
  });

  test('requestPermission returns the permission from the platform', () async {
    platform.permission = GalleryPermission.denied;

    expect(await gallery.requestPermission(), GalleryPermission.denied);
    expect(platform.calls, <String>['requestPermission']);
  });

  test('getAlbums returns the albums from the platform', () async {
    platform.albums = <GalleryAlbum>[
      const GalleryAlbum(id: '1', name: 'Camera', imageCount: 2),
    ];

    expect(await gallery.getAlbums(), <GalleryAlbum>[
      const GalleryAlbum(id: '1', name: 'Camera', imageCount: 2),
    ]);
    expect(platform.calls, <String>['getAlbums']);
  });

  test(
    'getImages without an album asks the platform for every image',
    () async {
      platform.images = <GalleryImage>[
        const GalleryImage(id: '7', name: 'a.jpg'),
      ];

      expect(await gallery.getImages(), <GalleryImage>[
        const GalleryImage(id: '7', name: 'a.jpg'),
      ]);
      expect(platform.calls, <String>['getImages']);
      expect(platform.arguments, <Object?>[null]);
    },
  );

  test('getImages passes the album id to the platform', () async {
    const album = GalleryAlbum(id: '42', name: 'Screenshots', imageCount: 1);

    await gallery.getImages(album: album);

    expect(platform.arguments, <Object?>['42']);
  });

  test('getThumbnail returns the bytes from the platform', () async {
    platform.thumbnail = Uint8List.fromList(<int>[1, 2, 3]);

    final Uint8List bytes = await gallery.getThumbnail(
      const GalleryImage(id: '7', name: 'a.jpg'),
      width: 200,
      height: 100,
    );

    expect(bytes, Uint8List.fromList(<int>[1, 2, 3]));
    expect(platform.calls, <String>['getThumbnail']);
    expect(platform.arguments.single, <String, Object?>{
      'id': '7',
      'width': 200,
      'height': 100,
    });
  });

  test(
    'getThumbnail rejects non-positive sizes without calling the platform',
    () async {
      const image = GalleryImage(id: '7', name: 'a.jpg');

      await expectLater(
        gallery.getThumbnail(image, width: 0, height: 100),
        throwsArgumentError,
      );
      await expectLater(
        gallery.getThumbnail(image, width: 200, height: -1),
        throwsArgumentError,
      );
      expect(platform.calls, isEmpty);
    },
  );

  test('getFile returns the file from the platform', () async {
    platform.filePath = '/cache/7.jpg';

    final File file = await gallery.getFile(
      const GalleryImage(id: '7', name: 'a.jpg'),
    );

    expect(file.path, '/cache/7.jpg');
    expect(platform.calls, <String>['getFile']);
    expect(platform.arguments, <Object?>['7']);
  });

  test('openSettings delegates to the platform', () async {
    await gallery.openSettings();

    expect(platform.calls, <String>['openSettings']);
  });

  test('presentLimitedLibraryPicker delegates to the platform', () async {
    await gallery.presentLimitedLibraryPicker();

    expect(platform.calls, <String>['presentLimitedLibraryPicker']);
  });

  test('clearCache delegates to the platform', () async {
    await gallery.clearCache();

    expect(platform.calls, <String>['clearCache']);
  });

  test('pickImages returns the files from the platform', () async {
    platform.pickedPaths = <String>['/cache/a.jpg', '/cache/b.jpg'];

    final List<File> files = await gallery.pickImages(maxCount: 5);

    expect(files.map((File file) => file.path), <String>[
      '/cache/a.jpg',
      '/cache/b.jpg',
    ]);
    expect(platform.calls, <String>['pickImages']);
    expect(platform.arguments, <Object?>[5]);
  });

  test('pickImages without a maximum passes null to the platform', () async {
    await gallery.pickImages();

    expect(platform.arguments, <Object?>[null]);
  });

  test(
    'pickImages rejects a non-positive maximum without calling the platform',
    () async {
      await expectLater(gallery.pickImages(maxCount: 0), throwsArgumentError);
      await expectLater(gallery.pickImages(maxCount: -3), throwsArgumentError);
      expect(platform.calls, isEmpty);
    },
  );

  test('the method channel implementation is the default platform', () {
    expect(defaultPlatform, isA<MethodChannelAllGalleryImages>());
  });
}
