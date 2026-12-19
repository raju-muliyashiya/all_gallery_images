import 'dart:io';
import 'dart:typed_data';

import 'package:all_gallery_images/all_gallery_images.dart';
import 'package:flutter/material.dart';

void main() => runApp(const GalleryApp());

/// The example app.
class GalleryApp extends StatelessWidget {
  /// Creates the example app.
  const GalleryApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'All Gallery Images',
      theme: ThemeData(colorSchemeSeed: Colors.indigo),
      home: const GalleryPage(),
    );
  }
}

/// Shows the images in the device gallery.
class GalleryPage extends StatefulWidget {
  /// Creates the gallery page.
  const GalleryPage({super.key});

  @override
  State<GalleryPage> createState() => _GalleryPageState();
}

class _GalleryPageState extends State<GalleryPage> {
  static const GalleryImages _gallery = GalleryImages();

  GalleryPermission? _permission;
  List<GalleryAlbum> _albums = const <GalleryAlbum>[];
  GalleryAlbum? _album;
  List<GalleryImage> _images = const <GalleryImage>[];
  Object? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  /// Reads the permission and, when it allows, the albums and images.
  Future<void> _refresh() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final GalleryPermission permission = await _gallery.checkPermission();
      var albums = const <GalleryAlbum>[];
      var images = const <GalleryImage>[];
      if (permission.isAuthorized) {
        albums = await _gallery.getAlbums();
        final GalleryAlbum? album = albums.contains(_album) ? _album : null;
        images = await _gallery.getImages(album: album);
        _album = album;
      } else {
        _album = null;
      }
      if (!mounted) return;
      setState(() {
        _permission = permission;
        _albums = albums;
        _images = images;
        _loading = false;
      });
    } on GalleryException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  Future<void> _requestPermission() async {
    try {
      final GalleryPermission permission = await _gallery.requestPermission();
      if (!mounted) return;
      if (permission.isAuthorized) {
        await _refresh();
      } else {
        setState(() => _permission = permission);
      }
    } on GalleryException catch (error) {
      _showError(error);
    }
  }

  Future<void> _pickPhotos() async {
    try {
      final List<File> files = await _gallery.pickImages();
      if (!mounted || files.isEmpty) return;
      await showModalBottomSheet<void>(
        context: context,
        builder: (BuildContext context) => _PickedPhotosSheet(files: files),
      );
    } on GalleryException catch (error) {
      _showError(error);
    }
  }

  Future<void> _selectMorePhotos() async {
    try {
      await _gallery.presentLimitedLibraryPicker();
    } on GalleryException catch (error) {
      _showError(error);
    }
  }

  void _showError(Object error) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('$error')));
  }

  void _openImage(GalleryImage image) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) =>
            _ImagePage(image: image, gallery: _gallery),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('All Gallery Images'),
        actions: <Widget>[
          IconButton(
            icon: const Icon(Icons.photo_library_outlined),
            tooltip: 'Pick photos',
            onPressed: _pickPhotos,
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
            onPressed: _refresh,
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    final Object? error = _error;
    if (error != null) {
      return _Message(
        text: '$error',
        action: TextButton(onPressed: _refresh, child: const Text('Try again')),
      );
    }
    final GalleryPermission? permission = _permission;
    if (permission == null || !permission.isAuthorized) {
      return _Message(
        text: permission == GalleryPermission.restricted
            ? 'Access to the photo library is restricted on this device.'
            : 'Allow access to show the photos on this device.',
        action: permission == GalleryPermission.denied
            ? TextButton(
                onPressed: _gallery.openSettings,
                child: const Text('Open settings'),
              )
            : TextButton(
                onPressed: _requestPermission,
                child: const Text('Allow access'),
              ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (permission == GalleryPermission.limited)
          MaterialBanner(
            content: const Text('Only the photos you selected are shown.'),
            actions: <Widget>[
              TextButton(
                onPressed: _selectMorePhotos,
                child: const Text('Select more'),
              ),
              TextButton(onPressed: _refresh, child: const Text('Refresh')),
            ],
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: DropdownButton<GalleryAlbum?>(
            value: _album,
            isExpanded: true,
            onChanged: (GalleryAlbum? album) {
              setState(() => _album = album);
              _refresh();
            },
            items: <DropdownMenuItem<GalleryAlbum?>>[
              const DropdownMenuItem<GalleryAlbum?>(child: Text('All images')),
              for (final GalleryAlbum album in _albums)
                DropdownMenuItem<GalleryAlbum?>(
                  value: album,
                  child: Text('${album.name} (${album.imageCount})'),
                ),
            ],
          ),
        ),
        Expanded(
          child: _images.isEmpty
              ? const Center(child: Text('No images found.'))
              : GridView.builder(
                  padding: const EdgeInsets.all(2),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                  ),
                  itemCount: _images.length,
                  itemBuilder: (BuildContext context, int index) {
                    final GalleryImage image = _images[index];
                    return Padding(
                      padding: const EdgeInsets.all(2),
                      child: _Thumbnail(
                        key: ValueKey<String>(image.id),
                        image: image,
                        gallery: _gallery,
                        onTap: () => _openImage(image),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

/// A centred message with an optional action.
class _Message extends StatelessWidget {
  const _Message({required this.text, this.action});

  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(text, textAlign: TextAlign.center),
            if (action != null)
              Padding(padding: const EdgeInsets.only(top: 12), child: action),
          ],
        ),
      ),
    );
  }
}

/// Loads and shows the thumbnail of an image.
class _Thumbnail extends StatefulWidget {
  const _Thumbnail({
    super.key,
    required this.image,
    required this.gallery,
    this.onTap,
  });

  final GalleryImage image;
  final GalleryImages gallery;
  final VoidCallback? onTap;

  @override
  State<_Thumbnail> createState() => _ThumbnailState();
}

class _ThumbnailState extends State<_Thumbnail> {
  late Future<Uint8List> _thumbnail;

  @override
  void initState() {
    super.initState();
    _thumbnail = _load();
  }

  @override
  void didUpdateWidget(_Thumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.image != oldWidget.image) {
      _thumbnail = _load();
    }
  }

  Future<Uint8List> _load() =>
      widget.gallery.getThumbnail(widget.image, width: 300, height: 300);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List>(
      future: _thumbnail,
      builder: (BuildContext context, AsyncSnapshot<Uint8List> snapshot) {
        final Uint8List? bytes = snapshot.data;
        return InkWell(
          onTap: widget.onTap,
          child: bytes == null
              ? const Center(
                  child: SizedBox.square(
                    dimension: 24,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              : Image.memory(bytes, fit: BoxFit.cover, gaplessPlayback: true),
        );
      },
    );
  }
}

/// Shows the original file of an image.
class _ImagePage extends StatelessWidget {
  const _ImagePage({required this.image, required this.gallery});

  final GalleryImage image;
  final GalleryImages gallery;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(image.name)),
      body: Center(
        child: FutureBuilder<File>(
          future: gallery.getFile(image),
          builder: (BuildContext context, AsyncSnapshot<File> snapshot) {
            if (snapshot.hasError) {
              return Text('${snapshot.error}');
            }
            final File? file = snapshot.data;
            return file == null
                ? const CircularProgressIndicator()
                : Image.file(file, fit: BoxFit.contain);
          },
        ),
      ),
    );
  }
}

/// Shows the photos chosen in the system photo picker.
class _PickedPhotosSheet extends StatelessWidget {
  const _PickedPhotosSheet({required this.files});

  final List<File> files;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              '${files.length} picked',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: files.length,
              itemBuilder: (BuildContext context, int index) {
                final File file = files[index];
                return ListTile(
                  leading: SizedBox.square(
                    dimension: 48,
                    child: Image.file(file, fit: BoxFit.cover),
                  ),
                  title: Text(file.uri.pathSegments.last),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
