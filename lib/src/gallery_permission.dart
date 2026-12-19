/// The app's access to the device's photo library.
enum GalleryPermission {
  /// The user has not been asked yet.
  ///
  /// Only reported on iOS. Android cannot tell "never asked" apart from
  /// "denied" until the first request has been made.
  notDetermined,

  /// Access is blocked by a policy, such as parental controls.
  ///
  /// Only reported on iOS. The user cannot grant access from the app.
  restricted,

  /// The user refused access, or the app has not declared the permission it
  /// needs.
  ///
  /// On Android the user can be asked again, unless they chose "Don't ask
  /// again". On iOS the only way forward is [GalleryImages.openSettings].
  denied,

  /// The user granted access to a selection of photos rather than the whole
  /// library.
  ///
  /// The gallery then contains only the selected photos. Call
  /// [GalleryImages.presentLimitedLibraryPicker] to let the user change the
  /// selection.
  limited,

  /// The user granted access to the whole library.
  granted;

  /// Whether the gallery can be read in this state.
  bool get isAuthorized => this == granted || this == limited;
}
