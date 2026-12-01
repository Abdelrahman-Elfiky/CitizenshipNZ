import Flutter
import UIKit
import WidgetKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  /// App Group shared with the CitizenshipWidget extension (enable the capability on both targets).
  static let appGroup = "group.nz.citizenship.citizenshipnz"
  static let snapshotKey = "cnz.widget.snapshot"
  private static let widgetHosts: Set<String> = ["dashboard", "residency"]

  /// Screen requested by a tapped widget (citizenshipnz://dashboard or citizenshipnz://residency), handed to Flutter once.
  private var pendingRoute: String?

  private var widgetChannel: FlutterMethodChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    configureWidgetChannel()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  /// Creates the widget channel once. The messenger comes from a plugin registrar (always available after plugin
  /// registration); the root view controller is only a fallback, because it can still be nil at launch.
  private func configureWidgetChannel() {
    guard widgetChannel == nil else { return }
    let messenger: FlutterBinaryMessenger
    if let m = registrar(forPlugin: "nz.citizenship.widget-bridge")?.messenger() {
      messenger = m
    } else if let controller = window?.rootViewController as? FlutterViewController {
      messenger = controller.binaryMessenger
    } else {
      return
    }
    let channel = FlutterMethodChannel(name: "nz.citizenship/widget", binaryMessenger: messenger)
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
    widgetChannel = channel
  }

  /// Widget taps arrive as citizenshipnz://<route>.
  override func application(_ app: UIApplication, open url: URL, options: [UIApplication.OpenURLOptionsKey: Any] = [:]) -> Bool {
    if url.scheme == "citizenshipnz", let host = url.host, AppDelegate.widgetHosts.contains(host) {
      pendingRoute = "/" + host
      configureWidgetChannel()
      pushPendingRoute()
      return true
    }
    return super.application(app, open: url, options: options)
  }

  /// Warm start: hand the route to Flutter immediately instead of waiting for it to poll on resume (which can run
  /// before this callback and miss the route). It stays pending until Dart confirms it accepted it, so a cold start
  /// (Dart handler not installed yet) or a rejected route falls back to "consumeLaunchRoute".
  private func pushPendingRoute() {
    guard let route = pendingRoute, let channel = widgetChannel else { return }
    channel.invokeMethod("openRoute", arguments: route) { [weak self] result in
      if let handled = result as? Bool, handled, self?.pendingRoute == route {
        self?.pendingRoute = nil
      }
    }
  }
}
