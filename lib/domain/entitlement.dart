/// What the user has paid for. Ordered from lowest to highest.
///
/// It belongs to the device, not to a diary.
enum Entitlement { free, plus, pro }

/// With several subscriptions at once the highest one counts.
Entitlement highestEntitlement(Iterable<Entitlement> entitlements) =>
    entitlements.fold(
      Entitlement.free,
      (highest, next) => next.index > highest.index ? next : highest,
    );

/// Everything that depends on the [Entitlement], and nothing else.
///
/// Records, history, prediction, the lock, backup and CSV are free. They are
/// not listed here, so no code can ask whether they are allowed.
class PaidFeatures {
  const PaidFeatures._({
    required this.customLabelLimit,
    required this.extraThemes,
    required this.cycleInfoInWidget,
    required this.patternDetails,
    required this.doctorReport,
  });

  /// Null means no limit.
  final int? customLabelLimit;
  final bool extraThemes;
  final bool cycleInfoInWidget;
  final bool patternDetails;
  final bool doctorReport;
}

PaidFeatures paidFeaturesOf(Entitlement entitlement) {
  final plus = entitlement != Entitlement.free;
  final pro = entitlement == Entitlement.pro;
  return PaidFeatures._(
    customLabelLimit: plus ? null : 3,
    extraThemes: plus,
    cycleInfoInWidget: plus,
    patternDetails: pro,
    doctorReport: pro,
  );
}

/// Whether one more custom label fits when there are [existing] ones.
///
/// Labels above the limit stay readable. This only decides about new ones.
bool canAddCustomLabel(Entitlement entitlement, {required int existing}) {
  final limit = paidFeaturesOf(entitlement).customLabelLimit;
  return limit == null || existing < limit;
}

/// The last answer of the store. It counts while the store cannot be asked.
class LastKnownEntitlement {
  const LastKnownEntitlement({
    required this.entitlement,
    required this.paidUntil,
    required this.confirmedAt,
  });

  /// How long the answer outlives the paid time. The reasons are in
  /// `docs/entitlement.md`.
  static const offlineAllowance = Duration(days: 30);

  final Entitlement entitlement;

  /// End of the paid period. Null if the store does not tell (Google Play).
  final DateTime? paidUntil;

  /// When the store gave the answer.
  final DateTime confirmedAt;

  /// The entitlement that counts at [now] without a new answer.
  Entitlement at(DateTime now) {
    final paidUntil = this.paidUntil;
    // In a grace period the end date is already in the past.
    final from = paidUntil != null && paidUntil.isAfter(confirmedAt)
        ? paidUntil
        : confirmedAt;
    return now.isBefore(from.add(offlineAllowance))
        ? entitlement
        : Entitlement.free;
  }
}
