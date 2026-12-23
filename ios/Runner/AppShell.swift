import Flutter
import UIKit

/// The data folder and the time in the background, for
/// `lib/services/app_shell.dart`, and the cover over the app.
enum AppShell {
  private static var leftAt: UInt64?
  private static var cover: UIWindow?

  static func register(with messenger: FlutterBinaryMessenger) {
    FlutterMethodChannel(name: "regula/app_shell", binaryMessenger: messenger)
      .setMethodCallHandler { call, result in
        switch call.method {
        case "dataDirectory":
          do {
            let folder = try FileManager.default.url(
              for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil,
              create: true)
            result(folder.path)
          } catch {
            // The system error text holds the path, so it is not passed on.
            result(FlutterError(code: "storage", message: nil, details: nil))
          }
        case "timeSinceBackground":
          result(leftAt.map { Int64((now() - $0) / 1_000_000) })
        default:
          result(FlutterMethodNotImplemented)
        }
      }
  }

  /// Counts while asleep, unlike CLOCK_UPTIME_RAW, and cannot be set.
  private static func now() -> UInt64 { clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW) }

  static func enteredBackground() { leftAt = now() }

  /// A plain window in the background color above everything the app shows,
  /// system alerts and sheets included. The same in every diary, no text.
  static func showCover(in scene: UIScene) {
    guard cover == nil, let scene = scene as? UIWindowScene else { return }
    let window = UIWindow(windowScene: scene)
    window.windowLevel = .alert + 1
    window.rootViewController = UIViewController()
    // `bg` in design/tokens.json.
    window.rootViewController?.view.backgroundColor = UIColor { traits in
      traits.userInterfaceStyle == .dark
        ? UIColor(red: 0x10 / 255, green: 0x11 / 255, blue: 0x14 / 255, alpha: 1)
        : UIColor(red: 0xF4 / 255, green: 0xF5 / 255, blue: 0xF3 / 255, alpha: 1)
    }
    // Not the key window: the text field below keeps the focus.
    window.isHidden = false
    cover = window
  }

  static func hideCover() {
    cover?.isHidden = true
    cover = nil
  }
}
