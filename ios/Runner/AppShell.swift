import Flutter
import UIKit

/// The data folder and the time in the background, for
/// `lib/services/app_shell.dart`, and the cover over the app.
enum AppShell {
  private static var leftAt: UInt64?
  private static var cover: UIWindow?
  private static var coverChannel: FlutterMethodChannel?

  /// Counts how often the app left the front. An answer that belongs to an
  /// earlier time in front does not take the cover away.
  private static var departures = 0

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
        case "takeBackgroundTime":
          result(leftAt.map { Int64((now() - $0) / 1_000_000) })
          leftAt = nil
        default:
          result(FlutterMethodNotImplemented)
        }
      }
    coverChannel = FlutterMethodChannel(name: "regula/native_cover", binaryMessenger: messenger)
  }

  /// Counts while asleep, unlike CLOCK_UPTIME_RAW, and cannot be set.
  private static func now() -> UInt64 { clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW) }

  /// The first time counts until Dart has asked for it.
  static func enteredBackground() { leftAt = leftAt ?? now() }

  static var isCovered: Bool { cover != nil }

  /// A plain window in the background color above everything the app shows,
  /// system alerts and sheets included. The same in every diary, no text.
  static func showCover(in scene: UIScene) {
    departures += 1
    guard let scene = scene as? UIWindowScene, cover?.windowScene !== scene else { return }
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

  /// Takes the cover away once Flutter has drawn what may be seen. Until then
  /// it stays and Flutter is asked again: a closed diary must not flash up.
  static func uncoverWhenReady() { ask(departures) }

  private static func ask(_ departure: Int) {
    guard cover != nil, departure == departures else { return }
    var waiting = true
    let again = { (seconds: Double) in
      DispatchQueue.main.asyncAfter(deadline: .now() + seconds) {
        guard waiting else { return }
        waiting = false
        ask(departure)
      }
    }
    coverChannel?.invokeMethod("mayUncover", arguments: nil) { reply in
      if reply as? Bool == true, departure == departures {
        waiting = false
        cover?.isHidden = true
        cover = nil
      } else {
        again(0.1)
      }
    }
    again(2)
  }
}
