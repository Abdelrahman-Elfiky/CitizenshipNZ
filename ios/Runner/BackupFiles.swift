import Flutter
import UIKit
import UniformTypeIdentifiers

/// Saving and opening backup files through the system Files screens, and writing a restored profile picture. The backup
/// itself is made and checked in Dart (lib/features/backup).
final class BackupFiles: NSObject {
  private static let maxBytes = 8 * 1024 * 1024
  private weak var registrar: FlutterPluginRegistrar?
  private var pending: FlutterResult?
  private var exporting: URL?
  private var channel: FlutterMethodChannel?

  func attach(to registrar: FlutterPluginRegistrar) {
    self.registrar = registrar
    let channel = FlutterMethodChannel(name: "nz.citizenship/backup", binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { return result(nil) }
      switch call.method {
      case "save":
        guard let args = call.arguments as? [String: String], let name = args["name"], let contents = args["contents"] else {
          return result(FlutterError(code: "bad_args", message: "expected name and contents", details: nil))
        }
        self.save(name: name, contents: contents, result: result)
      case "open":
        self.open(result)
      case "storePhoto":
        guard let data = (call.arguments as? FlutterStandardTypedData)?.data else {
          return result(FlutterError(code: "bad_args", message: "expected bytes", details: nil))
        }
        result(self.storePhoto(data))
      case "encrypt":
        self.encrypt(call.arguments as? [String: Any], result: result)
      case "decrypt":
        self.decrypt(call.arguments as? [String: Any], result: result)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    self.channel = channel
  }

  // Key derivation takes about a second by design, so it runs off the main thread.
  private func encrypt(_ args: [String: Any]?, result: @escaping FlutterResult) {
    guard let plaintext = args?["plaintext"] as? String, let passphrase = args?["passphrase"] as? String,
          let iterations = args?["iterations"] as? Int, let context = args?["context"] as? String else {
      return result(FlutterError(code: "bad_args", message: "expected text and passphrase", details: nil))
    }
    DispatchQueue.global(qos: .userInitiated).async {
      let sealed = BackupCrypto.seal(Data(plaintext.utf8), passphrase: passphrase, iterations: iterations, context: Data(context.utf8))
      DispatchQueue.main.async {
        guard let box = sealed else {
          return result(FlutterError(code: "encrypt", message: "The backup could not be encrypted", details: nil))
        }
        result(["salt": FlutterStandardTypedData(bytes: box.salt), "nonce": FlutterStandardTypedData(bytes: box.nonce),
                "data": FlutterStandardTypedData(bytes: box.data)])
      }
    }
  }

  private func decrypt(_ args: [String: Any]?, result: @escaping FlutterResult) {
    guard let passphrase = args?["passphrase"] as? String, let iterations = args?["iterations"] as? Int,
          let context = args?["context"] as? String, let salt = (args?["salt"] as? FlutterStandardTypedData)?.data,
          let nonce = (args?["nonce"] as? FlutterStandardTypedData)?.data,
          let data = (args?["data"] as? FlutterStandardTypedData)?.data else {
      return result(FlutterError(code: "bad_args", message: "expected an encrypted backup", details: nil))
    }
    DispatchQueue.global(qos: .userInitiated).async {
      let box = BackupCrypto.Sealed(salt: salt, nonce: nonce, data: data)
      let plain = BackupCrypto.open(box, passphrase: passphrase, iterations: iterations, context: Data(context.utf8))
      DispatchQueue.main.async {
        guard let text = plain.flatMap({ String(data: $0, encoding: .utf8) }) else {
          return result(FlutterError(code: "auth", message: "Wrong passphrase or altered file", details: nil))
        }
        result(text)
      }
    }
  }

  private func save(name: String, contents: String, result: @escaping FlutterResult) {
    guard pending == nil else { return result(FlutterError(code: "busy", message: "A file screen is open", details: nil)) }
    let url = FileManager.default.temporaryDirectory.appendingPathComponent((name as NSString).lastPathComponent)
    do {
      try Data(contents.utf8).write(to: url, options: .atomic)
    } catch {
      return result(FlutterError(code: "write", message: "The file could not be written", details: nil))
    }
    exporting = url
    present(UIDocumentPickerViewController(forExporting: [url], asCopy: true), result: result)
  }

  private func open(_ result: @escaping FlutterResult) {
    guard pending == nil else { return result(FlutterError(code: "busy", message: "A file screen is open", details: nil)) }
    present(UIDocumentPickerViewController(forOpeningContentTypes: [.json], asCopy: true), result: result)
  }

  private func present(_ picker: UIDocumentPickerViewController, result: @escaping FlutterResult) {
    guard var top = registrar?.viewController else {
      return finish(FlutterError(code: "no_screen", message: "No screen to present from", details: nil), using: result)
    }
    while let next = top.presentedViewController { top = next }
    pending = result
    picker.delegate = self
    top.present(picker, animated: true)
    picker.presentationController?.delegate = self
  }

  private func finish(_ value: Any?, using result: FlutterResult? = nil) {
    (result ?? pending)?(value)
    pending = nil
    if let url = exporting { try? FileManager.default.removeItem(at: url) } // the temporary copy holds personal data
    exporting = nil
  }

  /// Same folder and naming as AvatarPicker, so the app finds and prunes it the same way.
  private func storePhoto(_ data: Data) -> String? {
    guard UIImage(data: data) != nil,
          let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
    let directory = base.appendingPathComponent("avatar", isDirectory: true)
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

extension BackupFiles: UIDocumentPickerDelegate {
  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    if exporting != nil { return finish(true) }
    guard let url = urls.first,
          let size = (try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize, size <= BackupFiles.maxBytes,
          let text = try? String(contentsOf: url, encoding: .utf8) else {
      return finish(FlutterError(code: "unreadable", message: "That file could not be read", details: nil))
    }
    try? FileManager.default.removeItem(at: url) // the app's own temporary copy
    finish(text)
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    finish(exporting != nil ? false : nil)
  }
}

extension BackupFiles: UIAdaptivePresentationControllerDelegate {
  func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
    if pending != nil { finish(exporting != nil ? false : nil) }
  }
}
