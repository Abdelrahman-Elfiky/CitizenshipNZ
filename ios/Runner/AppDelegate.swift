import Flutter
import ImageIO
import PhotosUI
import UIKit
import WidgetKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  /// App Group shared with the CitizenshipWidget extension (enable the capability on both targets).
  static let appGroup = "group.nz.citizenship.citizenshipnz"
  static let snapshotKey = "cnz.widget.snapshot"

  /// Exists from launch so a route can be held even before the Flutter engine is ready.
  private let widgetBridge = WidgetBridge()
  private let avatarPicker = AvatarPicker()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  /// Plugins must be registered here, once the engine created by Main.storyboard exists. With the UIScene
  /// lifecycle there is no engine yet in didFinishLaunching, and registering there crashes at startup.
  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "nz.citizenship.widget-bridge") {
      widgetBridge.attach(to: registrar)
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "nz.citizenship.avatar-picker") {
      avatarPicker.attach(to: registrar)
    }
  }

  /// Widget taps on systems without scenes (iOS 12). With scenes, iOS calls the scene methods on WidgetBridge instead.
  override func application(_ app: UIApplication, open url: URL, options: [UIApplication.OpenURLOptionsKey: Any] = [:]) -> Bool {
    if widgetBridge.handle(url) {
      return true
    }
    return super.application(app, open: url, options: options)
  }
}

/// The home screen widget channel and its deep links (citizenshipnz://dashboard, citizenshipnz://residency).
/// Kept in this file so the Xcode project needs no new source file.
final class WidgetBridge: NSObject {
  private static let widgetHosts: Set<String> = ["dashboard", "residency"]

  /// Screen requested by a tapped widget, handed to Flutter once.
  private var pendingRoute: String?
  private var channel: FlutterMethodChannel?

  func attach(to registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "nz.citizenship/widget", binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { [weak self] call, result in
      switch call.method {
      case "update":
        // The Flutter app pushes the snapshot it calculated: store it for the widget and ask WidgetKit to redraw.
        guard let json = call.arguments as? String else {
          result(FlutterError(code: "bad_args", message: "expected a JSON string", details: nil))
          return
        }
        UserDefaults(suiteName: AppDelegate.appGroup)?.set(json, forKey: AppDelegate.snapshotKey)
        if #available(iOS 14.0, *) { WidgetCenter.shared.reloadAllTimelines() }
        result(nil)
      case "consumeLaunchRoute":
        let r = self?.pendingRoute
        self?.pendingRoute = nil
        result(r)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    self.channel = channel
    if #available(iOS 13.0, *) {
      registrar.addSceneDelegate(self)
    }
  }

  /// Accepts only the widget's own URLs. Returns true when the URL was one of them.
  func handle(_ url: URL) -> Bool {
    guard url.scheme == "citizenshipnz", let host = url.host, WidgetBridge.widgetHosts.contains(host) else {
      return false
    }
    pendingRoute = "/" + host
    pushPendingRoute()
    return true
  }

  /// Warm start: hand the route to Flutter immediately instead of waiting for it to poll on resume (which can run
  /// before this callback and miss the route). It stays pending until Dart confirms it accepted it, so a cold start
  /// (Dart handler not installed yet) or a rejected route falls back to "consumeLaunchRoute".
  private func pushPendingRoute() {
    guard let route = pendingRoute, let channel = channel else { return }
    channel.invokeMethod("openRoute", arguments: route) { [weak self] result in
      if let handled = result as? Bool, handled, self?.pendingRoute == route {
        self?.pendingRoute = nil
      }
    }
  }
}

/// Returning true for a widget URL keeps Flutter's own deep linking from also routing the raw URL.
@available(iOS 13.0, *)
extension WidgetBridge: FlutterSceneLifeCycleDelegate {
  /// Cold start from a widget tap.
  func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions?
  ) -> Bool {
    var handled = false
    for context in connectionOptions?.urlContexts ?? [] {
      if handle(context.url) { handled = true }
    }
    return handled
  }

  /// Widget tap while the app is already running or in the background.
  func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) -> Bool {
    var handled = false
    for context in URLContexts {
      if handle(context.url) { handled = true }
    }
    return handled
  }
}

/// Optional profile picture. The system photo picker runs outside the app and hands back only the chosen image, so no
/// photo-library permission (and no Info.plist usage string) is needed. A small square JPEG is kept in Application
/// Support. Same channel and methods as the Android side. Kept in this file so the Xcode project needs no new source.
final class AvatarPicker: NSObject {
  private static let side: CGFloat = 512
  private var pending: FlutterResult?
  private weak var registrar: FlutterPluginRegistrar?
  private var channel: FlutterMethodChannel?

  func attach(to registrar: FlutterPluginRegistrar) {
    self.registrar = registrar
    let channel = FlutterMethodChannel(name: "nz.citizenship/avatar", binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { return result(nil) }
      switch call.method {
      case "pick":
        self.pick(result)
      case "prune":
        self.prune(keeping: call.arguments as? String)
        result(nil)
      // The app's container path changes between installs and updates, so a saved picture is found again by name.
      case "resolve":
        guard let name = call.arguments as? String, let url = self.folder()?.appendingPathComponent(name),
              FileManager.default.fileExists(atPath: url.path) else { return result(nil) }
        result(url.path)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    self.channel = channel
  }

  private func folder() -> URL? {
    guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
    return base.appendingPathComponent("avatar", isDirectory: true)
  }

  private func prune(keeping keep: String?) {
    guard let directory = self.folder(),
          let names = try? FileManager.default.contentsOfDirectory(atPath: directory.path) else { return }
    for name in names where name != keep {
      try? FileManager.default.removeItem(at: directory.appendingPathComponent(name))
    }
  }

  private func pick(_ result: @escaping FlutterResult) {
    guard #available(iOS 14.0, *) else {
      return result(FlutterError(code: "unsupported", message: "Needs iOS 14 or later", details: nil))
    }
    guard pending == nil else {
      return result(FlutterError(code: "busy", message: "A picker is already open", details: nil))
    }
    guard var top = registrar?.viewController else {
      return result(FlutterError(code: "no_picker", message: "No screen to present from", details: nil))
    }
    while let next = top.presentedViewController { top = next }
    var configuration = PHPickerConfiguration()
    configuration.filter = .images
    configuration.selectionLimit = 1
    let picker = PHPickerViewController(configuration: configuration)
    picker.delegate = self
    pending = result
    top.present(picker, animated: true)
    picker.presentationController?.delegate = self
  }

  private func finish(_ value: Any?) {
    DispatchQueue.main.async {
      self.pending?(value)
      self.pending = nil
    }
  }

  /// A small upright copy of the picture in `url`, made by ImageIO without decoding the full-size original (a 48 MP
  /// photo would otherwise take well over 150 MB). Its shorter side is about 512 pixels, ready to crop square.
  private func thumbnail(of url: URL) -> CGImage? {
    let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
    guard let source = CGImageSourceCreateWithURL(url as CFURL, sourceOptions),
          let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, sourceOptions) as? [CFString: Any],
          let width = (properties[kCGImagePropertyPixelWidth] as? NSNumber)?.doubleValue,
          let height = (properties[kCGImagePropertyPixelHeight] as? NSNumber)?.doubleValue,
          width > 0, height > 0 else { return nil }
    // ImageIO limits the longer side, so scale the limit by the aspect ratio; very long panoramas are capped.
    let longest = max(width, height)
    let wanted = (Double(AvatarPicker.side) * longest / min(width, height)).rounded(.up)
    let maxPixelSize = Int(min(wanted, longest, Double(AvatarPicker.side) * 4))
    let options = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true, // applies the photo's orientation
      kCGImageSourceShouldCacheImmediately: true,
      kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
    ] as CFDictionary
    return CGImageSourceCreateThumbnailAtIndex(source, 0, options)
  }

  /// Centre square, at most 512 pixels, written as a JPEG into Application Support. Returns its path.
  private func store(_ image: CGImage) -> String? {
    let width = CGFloat(image.width)
    let height = CGFloat(image.height)
    let shortest = min(width, height)
    guard shortest > 0, let directory = self.folder() else { return nil }
    let side = min(AvatarPicker.side, shortest)
    let scale = side / shortest
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    format.opaque = true
    let data = UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).jpegData(withCompressionQuality: 0.85) { _ in
      let size = CGSize(width: width * scale, height: height * scale)
      UIImage(cgImage: image).draw(in: CGRect(x: (side - size.width) / 2, y: (side - size.height) / 2, width: size.width, height: size.height))
    }
    do {
      try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
      let file = directory.appendingPathComponent("avatar_\(Int(Date().timeIntervalSince1970 * 1000)).jpg")
      try data.write(to: file, options: .atomic)
      return file.path
    } catch {
      return nil
    }
  }
}

@available(iOS 14.0, *)
extension AvatarPicker: PHPickerViewControllerDelegate {
  func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
    picker.dismiss(animated: true)
    guard let provider = results.first?.itemProvider else { return finish(nil) } // cancelled
    let unreadable = FlutterError(code: "unreadable", message: "That image could not be read", details: nil)
    let imageType = "public.image"
    guard provider.hasItemConformingToTypeIdentifier(imageType) else { return finish(unreadable) }
    // The system provides a file that exists only until this closure returns, so it is read here, and no copy of the
    // original is made by the app.
    provider.loadFileRepresentation(forTypeIdentifier: imageType) { [weak self] url, _ in
      guard let self = self else { return }
      let path: String? = autoreleasepool {
        guard let url = url, let small = self.thumbnail(of: url) else { return nil }
        return self.store(small)
      }
      if let path = path {
        self.finish(path)
      } else {
        self.finish(unreadable)
      }
    }
  }
}

extension AvatarPicker: UIAdaptivePresentationControllerDelegate {
  /// The sheet was swiped away without the picker reporting anything.
  func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
    finish(nil)
  }
}
