## 1.0.0

Complete rewrite of the plugin around a modern API.

### Breaking changes

- `GalleryImages().getStorageImages()` and the `StorageImages` and `Images` models are removed.
  Use `getImages()`, `getThumbnail()` and `getFile()` instead. See "Migrating from 0.1.x" in the
  README.
- Images are no longer exported to files up front. On iOS the old version copied the whole library
  into temporary files; thumbnails and original files are now loaded on demand.
- Permission denial now throws a `GalleryPermissionException` instead of returning `null`.
- The minimum supported versions are Flutter 3.44, Dart 3.12, Android API 24 and iOS 15.
- The plugin no longer declares Android permissions in its own manifest, so apps that only use
  `pickImages()` request nothing. Apps that read the gallery must declare the permissions listed in
  the README.
- The plugin no longer requests `WRITE_EXTERNAL_STORAGE`.

### Added

- `getAlbums()` and `getImages(album:)` for listing albums and the images they contain.
- `getThumbnail()` for loading a JPEG thumbnail of an image at a requested size.
- `getFile()` for copying the original file of an image into the app's cache.
- `checkPermission()`, `requestPermission()`, `openSettings()` and `presentLimitedLibraryPicker()`
  for handling permission, including limited access to selected photos.
- `pickImages()` for choosing photos with the system photo picker, which needs no permission.
- `clearCache()` for deleting the files the plugin has copied.
- Typed exceptions: `GalleryPermissionException`, `GalleryImageNotFoundException` and
  `GalleryOperationException`.
- `GalleryImage` now carries the width, height, creation date, file size and MIME type of the
  image.
- The Android and iOS implementations now use the platform's latest photo APIs: MediaStore with
  `READ_MEDIA_IMAGES` and `READ_MEDIA_VISUAL_USER_SELECTED` on Android, and PhotoKit with
  read-write authorization on iOS.
- Swift Package Manager support alongside CocoaPods.
- An `integration_test` suite for the example app.

### Fixed

- Reading the gallery no longer hangs when the library is empty or an image cannot be loaded.
- Listing images twice no longer returns duplicates.
- The MediaStore query no longer runs on the main thread.
- The example app's widget test no longer looks for text that never existed.

## 0.1.0+1

- Updated README and LICENSE

## 0.1.0

Initial release.
