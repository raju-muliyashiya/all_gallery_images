import 'dart:convert';

import 'package:all_gallery_images_example/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// A 1x1 transparent PNG.
final Uint8List _pixel = Uint8List.fromList(
  base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const MethodChannel channel = MethodChannel('plugins.io/all_gallery_images');
  final List<MethodCall> calls = <MethodCall>[];
  late String permission;

  setUp(() {
    calls.clear();
    permission = 'notDetermined';
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
          calls.add(call);
          if (call.method == 'requestPermission') permission = 'granted';
          return switch (call.method) {
            'checkPermission' => permission,
            'requestPermission' => permission,
            'getAlbums' => <Object?>[
              <Object?, Object?>{'id': '1', 'name': 'Camera', 'imageCount': 1},
            ],
            'getImages' => <Object?>[
              <Object?, Object?>{
                'id': '10',
                'name': 'IMG_0001.jpg',
                'width': 4032,
                'height': 3024,
                'createdAt': 1700000000000,
                'fileSize': 2048000,
                'mimeType': 'image/jpeg',
              },
            ],
            'getThumbnail' => _pixel,
            _ => null,
          };
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  testWidgets('asks for permission and shows the gallery once it is granted', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const GalleryApp());
    await tester.pumpAndSettle();

    expect(
      find.text('Allow access to show the photos on this device.'),
      findsOneWidget,
    );
    expect(find.text('All images'), findsNothing);

    await tester.tap(find.text('Allow access'));
    await tester.pumpAndSettle();

    expect(
      calls.map((MethodCall call) => call.method),
      containsAllInOrder(<String>[
        'checkPermission',
        'requestPermission',
        'checkPermission',
        'getAlbums',
        'getImages',
        'getThumbnail',
      ]),
    );
    expect(find.text('All images'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);

    await tester.tap(find.text('All images'));
    await tester.pumpAndSettle();
    expect(find.text('Camera (1)'), findsOneWidget);
  });

  testWidgets('offers the settings when permission was denied', (
    WidgetTester tester,
  ) async {
    permission = 'denied';

    await tester.pumpWidget(const GalleryApp());
    await tester.pumpAndSettle();

    expect(find.text('Open settings'), findsOneWidget);
    expect(calls.map((MethodCall call) => call.method), <String>[
      'checkPermission',
    ]);
  });

  testWidgets('shows a banner when only selected photos are allowed', (
    WidgetTester tester,
  ) async {
    permission = 'limited';

    await tester.pumpWidget(const GalleryApp());
    await tester.pumpAndSettle();

    expect(
      find.text('Only the photos you selected are shown.'),
      findsOneWidget,
    );
    expect(find.text('Select more'), findsOneWidget);
  });
}
