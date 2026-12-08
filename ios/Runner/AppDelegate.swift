import Flutter
import UIKit
import WidgetKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  /// App Group shared with the CitizenshipWidget extension. Set once by the APP_GROUP_ID build setting, which also
  /// fills the entitlements of both targets.
  static let appGroup = Bundle.main.object(forInfoDictionaryKey: "AppGroupIdentifier") as? String ?? ""
  static let snapshotKey = "cnz.widget.snapshot"

  /// Exists from launch so a route can be held even before the Flutter engine is ready.
  private let widgetBridge = WidgetBridge()
  private let avatarPicker = AvatarPicker()
  private let backupFiles = BackupFiles()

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
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "nz.citizenship.backup-files") {
      backupFiles.attach(to: registrar)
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
