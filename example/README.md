# all_gallery_images_example

Demonstrates how to use the `all_gallery_images` plugin:

- asking for permission and handling denied, restricted and limited access;
- listing albums and showing the images of the selected album;
- loading thumbnails and original files on demand;
- picking photos with the system photo picker, which needs no permission.

## Running

```sh
flutter run
```

The app already declares the Android permissions and the iOS `Info.plist` key that the plugin
needs. See the plugin README for what to add to your own app.
