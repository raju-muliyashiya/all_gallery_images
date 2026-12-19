import Flutter
import Photos
import PhotosUI
import UIKit
import UniformTypeIdentifiers

/// Reads the images in the device gallery and opens the system photo picker.
public class AllGalleryImagesPlugin: NSObject, FlutterPlugin {
  private static let channelName = "plugins.io/all_gallery_images"
  private static let cacheDirectoryName = "all_gallery_images"
  private static let jpegQuality: CGFloat = 0.85

  private let workQueue = DispatchQueue(label: "plugins.io.all_gallery_images", qos: .userInitiated)
  private var pendingPickerResult: FlutterResult?

  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: channelName, binaryMessenger: registrar.messenger())
    let instance = AllGalleryImagesPlugin()
    registrar.addMethodCallDelegate(instance, channel: channel)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let arguments = call.arguments as? [String: Any]
    switch call.method {
    case "checkPermission":
      result(currentPermission().wireName)

    case "requestPermission":
      requestPermission(result: result)

    case "getAlbums":
      read(result: result) { completion in completion(.success(Self.listAlbums())) }

    case "getImages":
      let albumId = arguments?["albumId"] as? String
      read(result: result) { completion in completion(.success(Self.listImages(albumId: albumId))) }

    case "getThumbnail":
      guard let id = arguments?["id"] as? String,
        let width = arguments?["width"] as? Int,
        let height = arguments?["height"] as? Int,
        width >= 1, height >= 1
      else {
        result(Self.invalidArguments("getThumbnail needs an id, a width and a height greater than zero."))
        return
      }
      thumbnail(id: id, width: width, height: height, result: result)

    case "getFile":
      guard let id = arguments?["id"] as? String else {
        result(Self.invalidArguments("getFile needs an id."))
        return
      }
      file(id: id, result: result)

    case "openSettings":
      openSettings(result: result)

    case "presentLimitedLibraryPicker":
      presentLimitedLibraryPicker(result: result)

    case "clearCache":
      workQueue.async {
        try? FileManager.default.removeItem(at: Self.cacheDirectory)
        DispatchQueue.main.async { result(nil) }
      }

    case "pickImages":
      pickImages(maxCount: arguments?["maxCount"] as? Int, result: result)

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // MARK: - Permissions

  private func currentPermission() -> GalleryPermission {
    switch PHPhotoLibrary.authorizationStatus(for: .readWrite) {
    case .notDetermined: return .notDetermined
    case .restricted: return .restricted
    case .denied: return .denied
    case .limited: return .limited
    case .authorized: return .granted
    @unknown default: return .denied
    }
  }

  private func requestPermission(result: @escaping FlutterResult) {
    guard PHPhotoLibrary.authorizationStatus(for: .readWrite) == .notDetermined else {
      result(currentPermission().wireName)
      return
    }
    PHPhotoLibrary.requestAuthorization(for: .readWrite) { _ in
      DispatchQueue.main.async { result(self.currentPermission().wireName) }
    }
  }

  /// Runs `work` off the main thread if the gallery may be read, and reports why it may not.
  private func read<T>(
    result: @escaping FlutterResult,
    _ work: @escaping (@escaping (Result<T, Error>) -> Void) -> Void
  ) {
    let permission = currentPermission()
    guard permission.isAuthorized else {
      result(FlutterError(code: "PERMISSION_DENIED", message: permission.wireName, details: nil))
      return
    }
    workQueue.async {
      work { outcome in
        DispatchQueue.main.async {
          switch outcome {
          case .success(let value): result(value)
          case .failure(let error): result(Self.flutterError(error))
          }
        }
      }
    }
  }

  // MARK: - Gallery

  private static func listAlbums() -> [[String: Any]] {
    var albums: [[String: Any]] = []
    for type in [PHAssetCollectionType.album, .smartAlbum] {
      let collections = PHAssetCollection.fetchAssetCollections(with: type, subtype: .any, options: nil)
      collections.enumerateObjects { collection, _, _ in
        let count = PHAsset.fetchAssets(in: collection, options: imageOptions()).count
        guard count > 0 else { return }
        albums.append([
          "id": collection.localIdentifier,
          "name": collection.localizedTitle ?? "",
          "imageCount": count,
        ])
      }
    }
    return albums.sorted {
      ($0["name"] as? String ?? "").localizedCaseInsensitiveCompare($1["name"] as? String ?? "")
        == .orderedAscending
    }
  }

  private static func listImages(albumId: String?) -> [[String: Any]] {
    let options = imageOptions()
    options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]

    let assets: PHFetchResult<PHAsset>
    if let albumId {
      let collections = PHAssetCollection.fetchAssetCollections(withLocalIdentifiers: [albumId], options: nil)
      guard let collection = collections.firstObject else { return [] }
      assets = PHAsset.fetchAssets(in: collection, options: options)
    } else {
      assets = PHAsset.fetchAssets(with: .image, options: options)
    }

    var images: [[String: Any]] = []
    assets.enumerateObjects { asset, _, _ in
      let name = originalFileName(of: asset)
      images.append([
        "id": asset.localIdentifier,
        "name": name,
        "width": asset.pixelWidth,
        "height": asset.pixelHeight,
        "createdAt": asset.creationDate.map { Int64($0.timeIntervalSince1970 * 1000) } as Any? ?? NSNull(),
        "mimeType": UTType(filenameExtension: (name as NSString).pathExtension)?.preferredMIMEType
          as Any? ?? NSNull(),
      ])
    }
    return images
  }

  private static func imageOptions() -> PHFetchOptions {
    let options = PHFetchOptions()
    options.predicate = NSPredicate(format: "mediaType == %d", PHAssetMediaType.image.rawValue)
    return options
  }

  private static func originalFileName(of asset: PHAsset) -> String {
    PHAssetResource.assetResources(for: asset).first { $0.type == .photo }?.originalFilename ?? ""
  }

  private static func asset(with id: String) -> PHAsset? {
    PHAsset.fetchAssets(withLocalIdentifiers: [id], options: nil).firstObject
  }

  // MARK: - Thumbnails and files

  private func thumbnail(id: String, width: Int, height: Int, result: @escaping FlutterResult) {
    read(result: result) { (completion: @escaping (Result<FlutterStandardTypedData, Error>) -> Void) in
      guard let asset = Self.asset(with: id) else {
        completion(.failure(GalleryError.notFound(id)))
        return
      }
      let options = PHImageRequestOptions()
      options.deliveryMode = .highQualityFormat
      options.resizeMode = .exact
      options.version = .current
      options.isNetworkAccessAllowed = true
      let size = CGSize(width: width, height: height)
      PHImageManager.default().requestImage(
        for: asset, targetSize: size, contentMode: .aspectFit, options: options
      ) { image, info in
        guard let data = image?.jpegData(compressionQuality: Self.jpegQuality) else {
          completion(.failure(Self.imageError(id: id, info: info)))
          return
        }
        completion(.success(FlutterStandardTypedData(bytes: data)))
      }
    }
  }

  private func file(id: String, result: @escaping FlutterResult) {
    read(result: result) { (completion: @escaping (Result<String, Error>) -> Void) in
      guard let asset = Self.asset(with: id) else {
        completion(.failure(GalleryError.notFound(id)))
        return
      }
      let options = PHImageRequestOptions()
      options.deliveryMode = .highQualityFormat
      options.version = .current
      options.isNetworkAccessAllowed = true
      PHImageManager.default().requestImageDataAndOrientation(for: asset, options: options) {
        data, _, _, info in
        guard let data else {
          completion(.failure(Self.imageError(id: id, info: info)))
          return
        }
        do {
          let url = try Self.store(data: data, name: Self.originalFileName(of: asset), id: id)
          completion(.success(url.path))
        } catch {
          completion(.failure(error))
        }
      }
    }
  }

  private static func imageError(id: String, info: [AnyHashable: Any]?) -> Error {
    if let error = info?[PHImageErrorKey] as? Error {
      return GalleryError.operationFailed(error.localizedDescription)
    }
    return GalleryError.notFound(id)
  }

  /// Writes `data` into the cache and returns the file, reusing an earlier copy when there is one.
  private static func store(data: Data, name: String, id: String) throws -> URL {
    let directory = cacheDirectory.appendingPathComponent("files", isDirectory: true)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let safeId = id.replacingOccurrences(of: "/", with: "_")
    let url = directory.appendingPathComponent("\(safeId)_\((name as NSString).lastPathComponent)")
    if FileManager.default.fileExists(atPath: url.path) { return url }
    try data.write(to: url, options: .atomic)
    return url
  }

  private static var cacheDirectory: URL {
    FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
      .appendingPathComponent(cacheDirectoryName, isDirectory: true)
  }

  // MARK: - System screens

  private func openSettings(result: @escaping FlutterResult) {
    DispatchQueue.main.async {
      guard let url = URL(string: UIApplication.openSettingsURLString),
        UIApplication.shared.canOpenURL(url)
      else {
        result(FlutterError(code: "OPERATION_FAILED", message: "The app settings could not be opened.", details: nil))
        return
      }
      UIApplication.shared.open(url) { _ in result(nil) }
    }
  }

  private func presentLimitedLibraryPicker(result: @escaping FlutterResult) {
    DispatchQueue.main.async {
      guard self.currentPermission() == .limited else {
        result(nil)
        return
      }
      guard let presenter = Self.rootViewController() else {
        result(FlutterError(code: "NO_ACTIVITY", message: "There is no screen to show the picker on.", details: nil))
        return
      }
      PHPhotoLibrary.shared().presentLimitedLibraryPicker(from: presenter)
      result(nil)
    }
  }

  private func pickImages(maxCount: Int?, result: @escaping FlutterResult) {
    guard maxCount == nil || maxCount! >= 1 else {
      result(Self.invalidArguments("maxCount must be greater than zero."))
      return
    }
    guard pendingPickerResult == nil else {
      result(FlutterError(code: "OPERATION_IN_PROGRESS", message: "The photo picker is already open.", details: nil))
      return
    }

    var configuration = PHPickerConfiguration()
    configuration.filter = .images
    configuration.selectionLimit = maxCount ?? 0
    // Keep the original file instead of a transcoded copy.
    configuration.preferredAssetRepresentationMode = .current

    let picker = PHPickerViewController(configuration: configuration)
    picker.delegate = self
    pendingPickerResult = result
    DispatchQueue.main.async {
      guard let presenter = Self.rootViewController() else {
        self.pendingPickerResult = nil
        result(FlutterError(code: "NO_ACTIVITY", message: "There is no screen to show the picker on.", details: nil))
        return
      }
      presenter.present(picker, animated: true)
    }
  }

  private static func rootViewController() -> UIViewController? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let window = scenes.flatMap(\.windows).first { $0.isKeyWindow } ?? scenes.first?.windows.first
    var controller = window?.rootViewController
    while let presented = controller?.presentedViewController {
      controller = presented
    }
    return controller
  }

  /// Copies a file from the photo picker into the cache. The source is deleted as soon as
  /// `loadFileRepresentation` returns, so this has to happen inside its handler.
  private static func copyPickedFile(from provider: NSItemProvider, completion: @escaping (URL?) -> Void) {
    let handler: (URL?, Error?) -> Void = { url, _ in
      guard let url else {
        completion(nil)
        return
      }
      do {
        let directory = cacheDirectory.appendingPathComponent("picked", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let name = (provider.suggestedName as NSString?)?.lastPathComponent ?? "image"
        let base = (name as NSString).deletingPathExtension
        let ext = url.pathExtension.isEmpty ? (name as NSString).pathExtension : url.pathExtension
        let fileName = ext.isEmpty ? base : "\(base).\(ext)"
        let target = directory.appendingPathComponent("picked_\(UUID().uuidString)_\(fileName)")
        try FileManager.default.copyItem(at: url, to: target)
        completion(target)
      } catch {
        completion(nil)
      }
    }
    provider.loadFileRepresentation(forTypeIdentifier: UTType.image.identifier, completionHandler: handler)
  }

  // MARK: - Errors

  private static func invalidArguments(_ message: String) -> FlutterError {
    FlutterError(code: "INVALID_ARGUMENT", message: message, details: nil)
  }

  private static func flutterError(_ error: Error) -> FlutterError {
    switch error {
    case GalleryError.notFound(let id):
      return FlutterError(code: "NOT_FOUND", message: id, details: nil)
    case GalleryError.operationFailed(let message):
      return FlutterError(code: "OPERATION_FAILED", message: message, details: nil)
    default:
      return FlutterError(code: "OPERATION_FAILED", message: error.localizedDescription, details: nil)
    }
  }
}

// MARK: - Photo picker

extension AllGalleryImagesPlugin: PHPickerViewControllerDelegate {
  public func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
    picker.dismiss(animated: true) {
      guard let result = self.pendingPickerResult else { return }
      self.pendingPickerResult = nil
      guard !results.isEmpty else {
        result([String]())
        return
      }

      var paths = [Int: String]()
      let lock = NSLock()
      let group = DispatchGroup()
      for (index, item) in results.enumerated() {
        group.enter()
        Self.copyPickedFile(from: item.itemProvider) { url in
          if let url {
            lock.lock()
            paths[index] = url.path
            lock.unlock()
          }
          group.leave()
        }
      }
      group.notify(queue: .main) {
        result((0..<results.count).compactMap { paths[$0] })
      }
    }
  }
}

// MARK: - Supporting types

/// The app's access to the photo library. The raw values match the Dart enum.
private enum GalleryPermission: String {
  case notDetermined
  case restricted
  case denied
  case limited
  case granted

  var wireName: String { rawValue }

  var isAuthorized: Bool { self == .granted || self == .limited }
}

private enum GalleryError: Error {
  case notFound(String)
  case operationFailed(String)
}
