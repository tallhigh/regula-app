import 'dart:convert';
import 'dart:typed_data';

import 'package:regula/services/key_vault/secure_store.dart';
import 'package:regula/services/key_vault/vault_crypto.dart';
import 'package:regula/services/key_vault/vault_failure.dart';
import 'package:sodium/sodium_sumo.dart';

/// Testler hızlı olsun diye zayıf ayar. Uygulama bunu kullanmaz.
const fastKdf = KdfParams(passes: 1, memoryKiB: 1024);

const promptText = (title: 'title', cancel: 'cancel');

Uint8List pin(String digits) => utf8.encode(digits);

/// Yapılan Argon2id türetmelerini sayar.
final class CountingCrypto extends VaultCrypto {
  CountingCrypto(super.sodium);

  static Future<CountingCrypto> load() async =>
      CountingCrypto(await SodiumSumoInit.init());

  int stretches = 0;

  /// Türetme sürerken bir kez çağrılır.
  void Function()? duringStretch;
  VaultFailure? failure;

  @override
  Future<SecureKey> stretch(
    SecureKey pin,
    KdfParams params,
    Uint8List salt,
  ) async {
    stretches++;
    final hook = duringStretch;
    duringStretch = null;
    hook?.call();
    if (failure case final failure?) throw failure;
    return super.stretch(pin, params, salt);
  }
}

/// Bellekte duran donanım deposu.
final class FakeStore implements SecureStore {
  final items = <String, Uint8List>{};
  final writes = <String>[];
  bool marker = false;
  bool locked = false;
  Duration clock = const Duration(hours: 1);

  Uint8List? biometricItem;
  bool biometricsReady = true;
  BiometricOutcome? nextBiometric;

  void _check() {
    if (locked) throw VaultFailure.deviceLocked;
  }

  @override
  Future<Uint8List?> read(String item) async {
    _check();
    final bytes = items[item];
    return bytes == null ? null : Uint8List.fromList(bytes);
  }

  @override
  Future<void> write(String item, Uint8List bytes) async {
    _check();
    writes.add(item);
    items[item] = Uint8List.fromList(bytes);
  }

  @override
  Future<void> delete(String item) async {
    _check();
    items.remove(item);
  }

  @override
  Future<bool> hasInstallMarker() async => marker;

  @override
  Future<void> writeInstallMarker() async => marker = true;

  @override
  Future<Duration> uptime() async => clock;

  @override
  Future<BiometricState> biometricState() async => !biometricsReady
      ? BiometricState.unavailable
      : biometricItem == null
      ? BiometricState.available
      : BiometricState.enabled;

  @override
  Future<BiometricOutcome> writeBiometric(
    Uint8List bytes,
    BiometricPromptText text,
  ) async {
    if (!biometricsReady) return BiometricOutcome.unavailable;
    biometricItem = Uint8List.fromList(bytes);
    return BiometricOutcome.done;
  }

  @override
  Future<(BiometricOutcome, Uint8List?)> readBiometric(
    BiometricPromptText text,
  ) async {
    final item = biometricItem;
    final outcome =
        nextBiometric ??
        (item == null ? BiometricOutcome.invalidated : BiometricOutcome.done);
    return (
      outcome,
      outcome == BiometricOutcome.done ? Uint8List.fromList(item!) : null,
    );
  }

  @override
  Future<void> deleteBiometric() async => biometricItem = null;
}
