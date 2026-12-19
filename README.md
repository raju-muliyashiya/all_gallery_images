# All Gallery Images

Lists the images in the device gallery on Android and iOS, and loads thumbnails or original files
when you ask for them.

- List every image, or only the images of an album, newest first.
- Load thumbnails and original files on demand, instead of copying the whole library up front.
- Handle permission properly, including "limited" access to selected photos.
- Pick photos with the system photo picker, which needs no permission at all.

## Requirements

| | Minimum |
|---|---|
| Flutter | 3.44 |
| Dart | 3.12 |
| Android | API 24 (Android 7.0) |
| iOS | 15.0 |

## Installation

```sh
flutter pub add all_gallery_images
```

## Platform setup

### Android

The plugin does not declare any permission itself, so your app only asks for what it uses.

To read the gallery, add these to your app's `android/app/src/main/AndroidManifest.xml`:

```xml
<uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE" android:maxSdkVersion="32" />
<uses-permission android:name="android.permission.READ_MEDIA_IMAGES" />
<uses-permission android:name="android.permission.READ_MEDIA_VISUAL_USER_SELECTED" />
```

An app that only calls `pickImages()` needs none of them.

If the permissions are missing, the gallery methods throw a `GalleryOperationException` with the
code `PERMISSION_NOT_DECLARED`.

> **Google Play restricts broad photo access.** `READ_MEDIA_IMAGES` is only allowed for apps whose
> core purpose needs the whole library, such as gallery, photo editing or social posting apps, and
> you must complete the declaration in Play Console. Apps that only need the user to choose a few
> photos should use `pickImages()` instead, which has no such requirement.
> See [Google Play's Photos and Videos permissions policy](https://support.google.com/googleplay/android-developer/answer/15800983).

### iOS

To read the gallery, add `NSPhotoLibraryUsageDescription` to your app's `ios/Runner/Info.plist`:

```xml
<key>NSPhotoLibraryUsageDescription</key>
<string>This app shows the photos in your library.</string>
```

An app that only calls `pickImages()` does not need this key.

## Usage

### Ask for permission

```dart
import 'package:all_gallery_images/all_gallery_images.dart';

const gallery = GalleryImages();

final permission = await gallery.requestPermission();
if (!permission.isAuthorized) {
  // The user said no. On iOS the only way back is the settings page.
  await gallery.openSettings();
  return;
}
```

`checkPermission()` reads the current state without showing a dialog.

### List images

```dart
final images = await gallery.getImages();            // every image, newest first
final albums = await gallery.getAlbums();            // sorted by name
final albumImages = await gallery.getImages(album: albums.first);
```

### Show thumbnails

```dart
final bytes = await gallery.getThumbnail(image, width: 300, height: 300);
Image.memory(bytes, fit: BoxFit.cover);
```

The thumbnail is JPEG, keeps the image's aspect ratio and fits within the size you ask for.

### Show the original file

```dart
final file = await gallery.getFile(image);
Image.file(file);
```

The file is copied into the app's cache the first time, and the copy is reused afterwards.
`clearCache()` deletes every copy the plugin has made, including picked photos.

### Pick photos without permission

```dart
final files = await gallery.pickImages();            // as many as the system allows
final one = await gallery.pickImages(maxCount: 1);
```

This opens the system photo picker and returns the chosen photos as files in the app's cache. An
empty list means the user cancelled.

## Permissions

| `GalleryPermission` | Meaning | Android | iOS |
|---|---|---|---|
| `notDetermined` | The user has not been asked yet. | Until the plugin has asked once | Yes |
| `denied` | The user refused, or the app lacks the permission. | Yes | Yes |
| `restricted` | Blocked by a policy, such as parental controls. | No | Yes |
| `limited` | Only the photos the user selected are visible. | Android 14 and later | iOS 14 and later |
| `granted` | The whole library is visible. | Yes | Yes |

`isAuthorized` is `true` for `granted` and `limited`. Every method that reads the gallery throws a
`GalleryPermissionException` otherwise.

With `limited` access, call `presentLimitedLibraryPicker()` to let the user change the selection,
then list the images again. It returns as soon as the system screen opens.

## Errors

Every error is a `GalleryException`.

| Exception | Thrown when |
|---|---|
| `GalleryPermissionException` | The gallery is read without permission. Carries the `permission`. |
| `GalleryImageNotFoundException` | The image was deleted after it was listed. Carries the `id`. |
| `GalleryOperationException` | A platform operation failed. Carries a `code` and a `message`. |

`GalleryOperationException` codes:

| Code | Meaning |
|---|---|
| `PERMISSION_NOT_DECLARED` | The app's Android manifest is missing the permission named in the message. |
| `NO_ACTIVITY` | The plugin is not attached to an activity or a screen. |
| `OPERATION_IN_PROGRESS` | A permission request or the photo picker is already open. |
| `INVALID_ARGUMENT` | The arguments are missing or out of range. |
| `OPERATION_FAILED` | Anything else, such as an unreadable file. |

## Platform differences

| | Android | iOS |
|---|---|---|
| `GalleryImage.fileSize` | Reported | `null` |
| `pickImages(maxCount:)` | Android 14 and later. Earlier versions open the file picker, where the limit is not enforced. | Enforced |
| `presentLimitedLibraryPicker()` | Android 14 and later | Yes |

## Migrating from 0.1.x

Version 1.0.0 is a rewrite, and the old API is gone.

| 0.1.x | 1.0.0 |
|---|---|
| `GalleryImages().getStorageImages()` | `gallery.getImages()` |
| `StorageImages.images` | The `List<GalleryImage>` returned by `getImages()` |
| `Images.imagePath` | `gallery.getFile(image)`, then `file.path` |
| `Images.displayName`, `Images.title` | `GalleryImage.name` |
| Permission denied returned `null` | `GalleryPermissionException` |

What changed:

- **No bulk export.** The old plugin returned a file path for every image, which meant iOS copied
  the whole library into temporary files. Images are now described by metadata, and you load a
  thumbnail or the original file only when you need it.
- **Permissions.** Add the manifest entries and the `Info.plist` key shown above. The plugin no
  longer asks for `WRITE_EXTERNAL_STORAGE`.
- **Requirements.** The minimum is now Flutter 3.44, Android API 24 and iOS 15.

## Limitations

- The whole list is returned in one call; there is no pagination. Cache it in your app.
- The plugin does not notify you when the library changes. Call `getImages()` again, for example
  when the app returns to the foreground.
- Only images are listed, not videos.

## Sponsors

Sponsored by [sparenumber.in](https://www.sparenumber.in/).

Managed by [appbot.in](https://www.appbot.in/).

## License

BSD 3-Clause. See [LICENSE](LICENSE).
