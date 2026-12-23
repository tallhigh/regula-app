import Flutter
import UserNotifications

/// Local notifications for `lib/services/notifications`. No push, no
/// background mode. iOS keeps the plan and shows it on its own.
///
/// The identifier is `<kind>.<moment>`, the moment as `YYYY-MM-DDTHH:MM`.
/// Errors carry a code only, never a system message.
enum LocalNotifications {
  private static var center: UNUserNotificationCenter { .current() }

  static func register(with messenger: FlutterBinaryMessenger) {
    FlutterMethodChannel(name: "regula/notifications", binaryMessenger: messenger)
      .setMethodCallHandler { call, result in
        let reply: (Any?) -> Void = { value in DispatchQueue.main.async { result(value) } }
        switch call.method {
        case "access":
          access(reply)
        case "requestAccess":
          // Asks once in the life of the installation. Later calls only answer.
          center.requestAuthorization(options: [.alert, .sound]) { _, _ in access(reply) }
        case "planned":
          planned(call.arguments as? String ?? "") { moments in reply(moments) }
        case "plan":
          plan(call.arguments as? [String: Any] ?? [:], reply)
        case "clear":
          clear(reply)
        default:
          result(FlutterMethodNotImplemented)
        }
      }
  }

  private static var failure: FlutterError {
    FlutterError(code: "notifications", message: nil, details: nil)
  }

  private static func access(_ reply: @escaping (Any?) -> Void) {
    center.getNotificationSettings { settings in
      switch settings.authorizationStatus {
      case .notDetermined: reply("askable")
      // A refusal and a switch in the settings look the same.
      case .denied: reply("refused")
      default: reply("granted")
      }
    }
  }

  private static func planned(_ kind: String, _ reply: @escaping ([String]) -> Void) {
    center.getPendingNotificationRequests { requests in
      let prefix = kind + "."
      reply(
        requests.map(\.identifier).filter { $0.hasPrefix(prefix) }
          .map { String($0.dropFirst(prefix.count)) })
    }
  }

  private static func plan(_ arguments: [String: Any], _ reply: @escaping (Any?) -> Void) {
    guard let kind = arguments["kind"] as? String,
      let moments = arguments["moments"] as? [String],
      let title = arguments["title"] as? String,
      let body = arguments["body"] as? String
    else { return reply(failure) }

    let content = UNMutableNotificationContent()
    content.title = title
    content.body = body
    content.sound = .default
    content.threadIdentifier = kind

    planned(kind) { old in
      // A request with the same identifier replaces the old one.
      let over = Set(old).subtracting(moments)
      center.removePendingNotificationRequests(withIdentifiers: over.map { kind + "." + $0 })

      let group = DispatchGroup()
      let lock = NSLock()
      var failed = false
      for moment in moments {
        group.enter()
        guard let trigger = trigger(moment) else {
          lock.withLock { failed = true }
          group.leave()
          continue
        }
        let request = UNNotificationRequest(
          identifier: kind + "." + moment, content: content, trigger: trigger)
        center.add(request) { error in
          if error != nil { lock.withLock { failed = true } }
          group.leave()
        }
      }
      group.notify(queue: .main) { reply(failed ? failure : nil) }
    }
  }

  /// The day in the calendar the user has set, with neither `calendar` nor
  /// `timeZone`. A calendar would pin the time zone of today, and without one
  /// the system reads the year in the user's calendar: 2026 never comes in the
  /// Buddhist one. Measured, see `docs/notifications.md`.
  ///
  /// The astronomical Islamic calendar does not find some of its own days again.
  /// Those get the Gregorian calendar: they do not follow a new time zone until the
  /// app is opened, but they come.
  private static func trigger(_ moment: String) -> UNCalendarNotificationTrigger? {
    let parts = moment.split(whereSeparator: { "-T:".contains($0) }).compactMap { Int($0) }
    let gregorian = Calendar(identifier: .gregorian)
    guard parts.count == 5 else { return nil }
    var day = DateComponents(
      calendar: gregorian, year: parts[0], month: parts[1], day: parts[2], hour: 12)
    guard let noon = gregorian.date(from: day) else { return nil }
    let own = Calendar.current.dateComponents([.era, .year, .month, .day], from: noon)
    var components = DateComponents(
      era: own.era, year: own.year, month: own.month, day: own.day, hour: parts[3],
      minute: parts[4])
    if own.isLeapMonth == true { components.isLeapMonth = true }
    let floating = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
    if let next = floating.nextTriggerDate(), gregorian.isDate(next, inSameDayAs: noon) {
      return floating
    }
    day.hour = parts[3]
    day.minute = parts[4]
    return UNCalendarNotificationTrigger(dateMatching: day, repeats: false)
  }

  private static func clear(_ reply: @escaping (Any?) -> Void) {
    center.removeAllPendingNotificationRequests()
    center.removeAllDeliveredNotifications()
    // Removing goes on in the background. The answer comes when it is done.
    center.getPendingNotificationRequests { requests in
      reply(requests.isEmpty ? nil : failure)
    }
  }
}
