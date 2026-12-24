import Flutter
import UIKit
import UniformTypeIdentifiers

/// The share sheet and the file picker for `lib/services/file_exchange.dart`.
/// The rules are in `docs/backup-screens.md`.
///
/// Runs on the main thread, only files are read and written elsewhere. Errors
/// carry a code only: a system message can hold the name of the file.
enum FileExchange {
  /// The open call. Whatever comes back for another one is dropped.
  private static var open: Transfer?

  static func register(with messenger: FlutterBinaryMessenger) {
    // The app may have been stopped while a sheet was open. Nothing else has
    // written a temporary file yet.
    remove { _ in true }
    FlutterMethodChannel(name: "regula/files", binaryMessenger: messenger)
      .setMethodCallHandler { call, result in
        switch call.method {
        case "handOver":
          guard let arguments = call.arguments as? [String: Any],
            let name = arguments["name"] as? String,
            let bytes = arguments["bytes"] as? FlutterStandardTypedData
          else { return result(failure) }
          handOver(name, bytes.data, result)
        case "pick":
          guard let maxBytes = call.arguments as? Int else { return result(failure) }
          pick(maxBytes, result)
        case "close":
          close()
          result(nil)
        default:
          result(FlutterMethodNotImplemented)
        }
      }
  }

  private static var failure: FlutterError {
    FlutterError(code: "files", message: nil, details: nil)
  }

  /// The scene if the app is in front and not covered.
  private static var front: UIWindowScene? {
    guard !AppShell.isCovered else { return nil }
    return UIApplication.shared.connectedScenes
      .first { $0.activationState == .foregroundActive } as? UIWindowScene
  }

  private static func close() { open.map { end($0, "cancelled") } }

  private static func begin(_ result: @escaping FlutterResult) -> Transfer {
    close()
    let transfer = Transfer(result)
    open = transfer
    return transfer
  }

  /// Takes the window away, deletes the copy and answers, once.
  fileprivate static func end(_ transfer: Transfer, _ answer: Any?) {
    guard open === transfer else { return }
    open = nil
    transfer.takeAway()
    remove { $0.lastPathComponent == transfer.folder || isInbox($0) }
    transfer.result(answer)
  }

  // Temporary files.

  private static func remove(where isOld: (URL) -> Bool) {
    let files = FileManager.default
    let all = try? files.contentsOfDirectory(
      at: files.temporaryDirectory, includingPropertiesForKeys: nil)
    for url in all ?? [] where isOld(url) { try? files.removeItem(at: url) }
  }

  /// Where the system puts the copy of a chosen file.
  private static func isInbox(_ url: URL) -> Bool { url.lastPathComponent.hasSuffix("-Inbox") }

  /// Each call has a folder of its own, so the end of one deletes nothing of
  /// the next.
  private static func write(_ data: Data, _ name: String, in folder: String) throws -> URL {
    let folder = FileManager.default.temporaryDirectory
      .appendingPathComponent(folder, isDirectory: true)
    try FileManager.default.createDirectory(
      at: folder, withIntermediateDirectories: true,
      attributes: [.protectionKey: FileProtectionType.complete])
    let file = folder.appendingPathComponent((name as NSString).lastPathComponent)
    try data.write(to: file, options: .completeFileProtection)
    return file
  }

  // The share sheet.

  private static func handOver(
    _ name: String, _ data: Data, _ result: @escaping FlutterResult
  ) {
    guard front != nil else { return result(failure) }
    let transfer = begin(result)
    DispatchQueue.global(qos: .userInitiated).async {
      let file = try? write(data, name, in: transfer.folder)
      DispatchQueue.main.async {
        guard open === transfer else {
          // Locked while it was written, maybe after the folder was deleted.
          return remove { $0.lastPathComponent == transfer.folder }
        }
        guard let file, let front else { return end(transfer, failure) }
        let sheet = UIActivityViewController(activityItems: [file], applicationActivities: nil)
        // Nothing of the diary goes to the clipboard.
        sheet.excludedActivityTypes = [.copyToPasteboard]
        sheet.completionWithItemsHandler = { _, completed, _, error in
          DispatchQueue.main.async {
            end(transfer, error != nil ? failure : completed ? "done" : "cancelled")
          }
        }
        transfer.show(sheet, in: front)
      }
    }
  }

  // The file picker.

  private static func pick(_ maxBytes: Int, _ result: @escaping FlutterResult) {
    guard let front else { return result(failure) }
    let transfer = begin(result)
    transfer.maxBytes = maxBytes
    // Any file: a renamed backup has no type, and the app declares none.
    let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.data], asCopy: true)
    picker.delegate = transfer
    transfer.show(picker, in: front)
    // Pulled down. The picker tells of its Cancel button only.
    picker.presentationController?.delegate = transfer
  }

  fileprivate static func read(_ url: URL, for transfer: Transfer) {
    guard open === transfer else { return remove(where: isInbox) }
    // The app is back at once, the answer comes when the file is read.
    transfer.takeAway()
    let maxBytes = transfer.maxBytes
    DispatchQueue.global(qos: .userInitiated).async {
      let answer = content(of: url, maxBytes) ?? failure
      try? FileManager.default.removeItem(at: url)
      DispatchQueue.main.async { end(transfer, answer) }
    }
  }

  /// Null if it cannot be read. Never reads more than one byte too many.
  private static func content(of url: URL, _ maxBytes: Int) -> Any? {
    if let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size > maxBytes {
      return "tooLarge"
    }
    guard let file = try? FileHandle(forReadingFrom: url) else { return nil }
    defer { try? file.close() }
    var data = Data()
    do {
      while data.count <= maxBytes,
        let part = try file.read(upToCount: maxBytes + 1 - data.count), !part.isEmpty
      { data.append(part) }
    } catch { return nil }
    if data.count > maxBytes { return "tooLarge" }
    return ["name": url.lastPathComponent, "bytes": FlutterStandardTypedData(bytes: data)]
  }
}

/// One call, from the question to the answer.
///
/// The system screen gets a window of its own. Over the view of Flutter a full
/// screen, such as the one of another app inside the share sheet, would count
/// as leaving the app and lock the diary, see `viewDidDisappear` in
/// `FlutterViewController.mm`. The window also goes away at once with
/// everything that the sheet has opened. The cover of `AppShell` lies above it.
private final class Transfer: NSObject, UIDocumentPickerDelegate,
  UIAdaptivePresentationControllerDelegate
{
  let result: FlutterResult
  let folder = "handover-" + UUID().uuidString
  var maxBytes = 0

  private var window: UIWindow?
  private weak var before: UIWindow?

  init(_ result: @escaping FlutterResult) { self.result = result }

  func show(_ screen: UIViewController, in scene: UIWindowScene) {
    before = scene.windows.first(where: \.isKeyWindow)
    let window = UIWindow(windowScene: scene)
    let host = UIViewController()
    window.rootViewController = host
    window.makeKeyAndVisible()
    self.window = window
    // An iPad shows the share sheet as a popover, which needs a place.
    if let popover = screen.popoverPresentationController {
      popover.sourceView = host.view
      popover.sourceRect = CGRect(
        x: host.view.bounds.midX, y: host.view.bounds.midY, width: 0, height: 0)
      popover.permittedArrowDirections = []
    }
    host.present(screen, animated: true)
  }

  func takeAway() {
    guard let window else { return }
    self.window = nil
    window.rootViewController?.dismiss(animated: false)
    window.isHidden = true
    before?.makeKey()
  }

  func documentPicker(
    _ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]
  ) {
    guard let url = urls.first else { return FileExchange.end(self, "cancelled") }
    FileExchange.read(url, for: self)
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    FileExchange.end(self, "cancelled")
  }

  func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
    // A chosen file is told first, if both come.
    DispatchQueue.main.async { [self] in
      if window != nil { FileExchange.end(self, "cancelled") }
    }
  }
}
