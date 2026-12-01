import Flutter
import UIKit
import WidgetKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  /// App Group shared with the CitizenshipWidget extension (enable the capability on both targets).
  static let appGroup = "group.nz.citizenship.citizenshipnz"
  static let snapshotKey = "cnz.widget.snapshot"

  /// Screen requested by a tapped widget (citizenshipnz://dashboard or citizenshipnz://residency), handed to Flutter once.
  private var pendingRoute: String?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)

    if let controller = window?.rootViewController as? FlutterViewController {
      let channel = FlutterMethodChannel(name: "nz.citizenship/widget", binaryMessenger: controller.binaryMessenger)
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
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  /// Widget taps arrive as citizenshipnz://<route>.
  override func application(_ app: UIApplication, open url: URL, options: [UIApplication.OpenURLOptionsKey: Any] = [:]) -> Bool {
    if url.scheme == "citizenshipnz", let host = url.host {
      pendingRoute = "/" + host
      return true
    }
    return super.application(app, open: url, options: options)
  }
}
