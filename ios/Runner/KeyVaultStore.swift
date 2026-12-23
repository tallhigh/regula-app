import Flutter
import LocalAuthentication
import Security

/// Keychain access for `lib/services/key_vault`. No key logic lives here.
///
/// Access class: `kSecAttrAccessibleWhenUnlockedThisDeviceOnly`. Items are
/// readable only while the device is unlocked and never leave this device.
/// The biometric item also needs `.biometryCurrentSet`: a passcode cannot open
/// it and a changed face or finger set invalidates it. There is no access
/// group, so widgets and extensions cannot read any item.
///
/// Errors carry a code only, never a value or a system message.
enum KeyVaultStore {
  private static let service = "com.softxware.regula.vault"
  /// Two names, one in use. A new item takes the free one, so the old item
  /// stays until the new one is stored. Both open the same vault.
  private static let biometricItems = ["bio", "bio2"]
  private static let queue = DispatchQueue(label: "regula.key_vault")

  private struct Failure: Error {
    let code: String

    init(_ status: OSStatus) {
      code = status == errSecInteractionNotAllowed ? "locked" : "storage"
    }
  }

  static func register(with messenger: FlutterBinaryMessenger) {
    FlutterMethodChannel(name: "regula/key_vault", binaryMessenger: messenger)
      .setMethodCallHandler { call, result in
        // Keychain calls block, the biometric read until the user answers.
        queue.async {
          let reply: Any?
          do {
            reply = try handle(call)
          } catch {
            let code = (error as? Failure)?.code ?? "storage"
            reply = FlutterError(code: code, message: nil, details: nil)
          }
          DispatchQueue.main.async { result(reply) }
        }
      }
  }

  private static func handle(_ call: FlutterMethodCall) throws -> Any? {
    let arguments = call.arguments as? [String: Any] ?? [:]
    let item = arguments["item"] as? String ?? ""
    let bytes = (arguments["bytes"] as? FlutterStandardTypedData)?.data ?? Data()

    switch call.method {
    case "read":
      return try read(item).map(FlutterStandardTypedData.init(bytes:))
    case "write":
      try write(item, bytes)
    case "delete":
      try delete(item)
    case "hasInstallMarker":
      return try hasMarker()
    case "writeInstallMarker":
      try writeMarker()
    case "uptime":
      // Counts while asleep, unlike CLOCK_UPTIME_RAW.
      return Int64(clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW) / 1_000_000)
    case "biometricState":
      return biometricState()
    case "writeBiometric":
      return try writeBiometric(bytes)
    case "readBiometric":
      return readBiometric(
        title: arguments["title"] as? String ?? "",
        cancel: arguments["cancel"] as? String ?? "")
    case "deleteBiometric":
      try deleteBiometric()
    default:
      return FlutterMethodNotImplemented
    }
    return nil
  }

  // MARK: Items

  private static func query(_ item: String) -> [CFString: Any] {
    [
      kSecClass: kSecClassGenericPassword,
      kSecAttrService: service,
      kSecAttrAccount: item,
      kSecAttrSynchronizable: false,
    ]
  }

  private static func read(_ item: String) throws -> Data? {
    var query = query(item)
    query[kSecReturnData] = true
    var found: CFTypeRef?
    let status = SecItemCopyMatching(query as CFDictionary, &found)
    if status == errSecItemNotFound { return nil }
    guard status == errSecSuccess, let data = found as? Data else { throw Failure(status) }
    return data
  }

  private static func write(_ item: String, _ data: Data) throws {
    let values: [CFString: Any] = [
      kSecValueData: data,
      kSecAttrAccessible: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
    ]
    var status = SecItemUpdate(query(item) as CFDictionary, values as CFDictionary)
    if status == errSecItemNotFound {
      let new = query(item).merging(values) { $1 }
      status = SecItemAdd(new as CFDictionary, nil)
    }
    guard status == errSecSuccess else { throw Failure(status) }
  }

  private static func delete(_ item: String) throws {
    let status = SecItemDelete(query(item) as CFDictionary)
    guard status == errSecSuccess || status == errSecItemNotFound else { throw Failure(status) }
  }

  // MARK: Install marker

  /// An empty file in the app container, which is deleted with the app while
  /// the Keychain stays. It has no protection class, so it can always be seen.
  private static func markerURL() throws -> URL {
    try FileManager.default
      .url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
      .appendingPathComponent("installed")
  }

  private static func hasMarker() throws -> Bool {
    do {
      return try markerURL().checkResourceIsReachable()
    } catch CocoaError.fileReadNoSuchFile, CocoaError.fileNoSuchFile {
      return false
    }
    // Any other error goes up: "unknown" must not look like "absent".
  }

  private static func writeMarker() throws {
    try Data().write(to: markerURL(), options: [.atomic, .noFileProtection])
  }

  // MARK: Biometrics

  private static func biometricState() -> String {
    var error: NSError?
    let ready = LAContext().canEvaluatePolicy(
      .deviceOwnerAuthenticationWithBiometrics, error: &error)
    guard ready || error?.code == LAError.biometryLockout.rawValue else { return "unavailable" }

    return storedBiometricItems().isEmpty ? "available" : "enabled"
  }

  /// Newest first. Two are left if the app stopped between storing the new item
  /// and deleting the old one.
  private static func storedBiometricItems() -> [String] {
    biometricItems
      .compactMap { item in biometricDate(item).map { (item, $0) } }
      .sorted { $0.1 > $1.1 }
      .map { $0.0 }
  }

  /// Nil if there is no such item. Asks for attributes only, not for the secret,
  /// and never shows a prompt. If the system wants one even for that, the item
  /// is there but counts as the older one.
  private static func biometricDate(_ item: String) -> Date? {
    let silent = LAContext()
    silent.interactionNotAllowed = true
    var query = query(item)
    query[kSecReturnAttributes] = true
    query[kSecUseAuthenticationContext] = silent
    var found: CFTypeRef?
    switch SecItemCopyMatching(query as CFDictionary, &found) {
    case errSecSuccess:
      let attributes = found as? [CFString: Any]
      return attributes?[kSecAttrModificationDate] as? Date ?? .distantPast
    case errSecInteractionNotAllowed:
      return .distantPast
    default:
      return nil
    }
  }

  /// Tries both names before it reports a failure.
  private static func deleteBiometric() throws {
    let results = biometricItems.map { item in Result { try delete(item) } }
    for result in results { try result.get() }
  }

  private static func writeBiometric(_ data: Data) throws -> String {
    guard
      LAContext().canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil),
      let access = SecAccessControlCreateWithFlags(
        nil, kSecAttrAccessibleWhenUnlockedThisDeviceOnly, .biometryCurrentSet, nil)
    else { return "unavailable" }

    let newest = storedBiometricItems().first
    let new = biometricItems.first { $0 != newest }!
    // May hold an item that a changed face or finger set made unreadable.
    try delete(new)
    var item = query(new)
    item[kSecValueData] = data
    item[kSecAttrAccessControl] = access
    let status = SecItemAdd(item as CFDictionary, nil)
    guard status == errSecSuccess else { throw Failure(status) }
    guard biometricDate(new) != nil else { throw Failure(errSecItemNotFound) }
    // If this fails the other item stays. It opens the same vault, the newer one
    // is read, and both are deleted together.
    for item in biometricItems where item != new { try? delete(item) }
    return "done"
  }

  private static func readBiometric(title: String, cancel: String) -> [String: Any] {
    let context = LAContext()
    context.localizedReason = title
    context.localizedCancelTitle = cancel
    context.localizedFallbackTitle = ""  // Hides the passcode button.

    var error: NSError?
    if !context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error),
      error?.code == LAError.biometryLockout.rawValue
    {
      return ["outcome": "lockedOut"]
    }

    // Newest first. The others follow in case the silent look missed them: a
    // missing item answers at once, without a prompt.
    let stored = storedBiometricItems()
    let order = stored + biometricItems.filter { !stored.contains($0) }
    var found: CFTypeRef?
    var status = errSecItemNotFound
    for item in order where status == errSecItemNotFound {
      var query = query(item)
      query[kSecReturnData] = true
      query[kSecUseAuthenticationContext] = context
      status = SecItemCopyMatching(query as CFDictionary, &found)
    }
    switch status {
    case errSecSuccess:
      guard let data = found as? Data else { return ["outcome": "unavailable"] }
      return ["outcome": "done", "bytes": FlutterStandardTypedData(bytes: data)]
    case errSecItemNotFound:
      return ["outcome": "invalidated"]
    case errSecUserCanceled:
      return ["outcome": "cancelled"]
    default:
      return ["outcome": "unavailable"]
    }
  }
}
