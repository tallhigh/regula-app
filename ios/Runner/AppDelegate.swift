import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    KeyVaultStore.register(with: engineBridge.applicationRegistrar.messenger())
    AppShell.register(with: engineBridge.applicationRegistrar.messenger())
    LocalNotifications.register(with: engineBridge.applicationRegistrar.messenger())
    FileExchange.register(with: engineBridge.applicationRegistrar.messenger())
    FlutterMethodChannel(
      name: "regula/file_protection",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    ).setMethodCallHandler { call, result in
      guard call.method == "protectDirectory", let path = call.arguments as? String else {
        result(FlutterMethodNotImplemented)
        return
      }
      do {
        try Self.protectDirectory(atPath: path)
        result(nil)
      } catch {
        // The system error text holds the path, so it is not passed on.
        result(FlutterError(code: "file_protection", message: nil, details: nil))
      }
    }
  }

  /// New files inherit the protection class of their folder. Files that are
  /// already there keep theirs, so they are set one by one.
  private static func protectDirectory(atPath path: String) throws {
    let files = FileManager.default
    let complete: [FileAttributeKey: Any] = [.protectionKey: FileProtectionType.complete]
    try files.setAttributes(complete, ofItemAtPath: path)
    for name in try files.contentsOfDirectory(atPath: path) {
      try files.setAttributes(complete, ofItemAtPath: path + "/" + name)
    }

    var url = URL(fileURLWithPath: path, isDirectory: true)
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    try url.setResourceValues(values)

    // Read back, because a silent failure would put the diary in a backup.
    url.removeAllCachedResourceValues()
    guard try url.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup == true
    else { throw CocoaError(.fileWriteUnknown) }
    #if !targetEnvironment(simulator)
      // The simulator has no data protection and reports no class.
      let protection = try files.attributesOfItem(atPath: path)[.protectionKey]
      guard protection as? FileProtectionType == .complete
      else { throw CocoaError(.fileWriteUnknown) }
    #endif
  }
}
