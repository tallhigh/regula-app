import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Opens other apps of the phone. The app itself never uses the network.
///
/// What the native side has to do is described in `docs/settings.md`. Until it
/// is there, [NoOutsideApps] says that nothing can be opened.
abstract interface class OutsideApps {
  Future<bool> canWriteMail();

  /// Opens a new mail to the support address with this text. Nothing is sent
  /// before the user does it there. False if no app opened.
  Future<bool> writeMail({required String subject, required String body});

  Future<bool> canManageSubscription();

  /// Opens the subscriptions of this phone in its store. False if it failed.
  Future<bool> manageSubscription();
}

class NoOutsideApps implements OutsideApps {
  const NoOutsideApps();

  @override
  Future<bool> canWriteMail() async => false;

  @override
  Future<bool> writeMail({
    required String subject,
    required String body,
  }) async => false;

  @override
  Future<bool> canManageSubscription() async => false;

  @override
  Future<bool> manageSubscription() async => false;
}

final outsideAppsProvider = Provider<OutsideApps>(
  (ref) => const NoOutsideApps(),
);

abstract interface class PhoneInfo {
  /// The model as the maker names it, for example `iPhone17,1`. Never the name
  /// the user gave the phone. Null if it is not known.
  Future<String?> model();
}

class NoPhoneInfo implements PhoneInfo {
  const NoPhoneInfo();

  @override
  Future<String?> model() async => null;
}

final phoneInfoProvider = Provider<PhoneInfo>((ref) => const NoPhoneInfo());
