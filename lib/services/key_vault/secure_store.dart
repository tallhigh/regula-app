import 'package:flutter/services.dart';
import 'package:regula/services/key_vault/vault_failure.dart';

enum BiometricState { unavailable, available, enabled }

enum BiometricOutcome {
  done,
  cancelled,

  /// Çok sayıda başarısız deneme. Sistem bir süre okumaz.
  lockedOut,

  /// Kayıtlı yüz veya parmak değişti. PIN istenir.
  invalidated,
  unavailable,
}

/// [bytes] yalnızca sonuç [BiometricOutcome.done] ise doludur. Kayıt türü
/// değildir, çünkü onun `toString` çıktısı baytları yazardı.
final class BiometricRead {
  const BiometricRead(this.outcome, [this.bytes]);

  final BiometricOutcome outcome;
  final Uint8List? bytes;
}

/// Sistem penceresinde görünen metinler. Çeviri dosyasından gelir.
typedef BiometricPromptText = ({String title, String cancel});

/// Kasanın depodaki kayıt adları. Hangi yuvanın hangisi olduğunu söylemez.
abstract final class StoreItem {
  static const vault = 'vault';
  static const attempts = 'attempts';
}

/// Donanım destekli depo. iOS'ta Keychain, Android'de Keystore anahtarıyla
/// şifreli dosya. Hatalar [VaultFailure] olarak gelir.
abstract interface class SecureStore {
  /// Kayıt kesin olarak yoksa `null`. Okunamıyorsa hata verir.
  Future<Uint8List?> read(String item);
  Future<void> write(String item, Uint8List bytes);
  Future<void> delete(String item);

  /// Uygulama silinince silinen işaret. iOS'ta Keychain'in önceki kurulumdan
  /// kaldığını anlamaya yarar.
  Future<bool> hasInstallMarker();
  Future<void> writeInstallMarker();

  /// Cihaz açıldığından beri geçen süre, uyku dahil.
  Future<Duration> uptime();

  Future<BiometricState> biometricState();
  Future<BiometricOutcome> writeBiometric(
    Uint8List bytes,
    BiometricPromptText text,
  );
  Future<BiometricRead> readBiometric(BiometricPromptText text);
  Future<void> deleteBiometric();
}

/// `ios/Runner/KeyVaultStore.swift` ve `KeyVaultStore.kt` karşılığı.
final class PlatformSecureStore implements SecureStore {
  const PlatformSecureStore();

  static const _channel = MethodChannel('regula/key_vault');

  Future<T?> _call<T>(String method, [Map<String, Object?>? arguments]) async {
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } on PlatformException catch (error) {
      throw switch (error.code) {
        'locked' => VaultFailure.deviceLocked,
        'damaged' => VaultFailure.damaged,
        _ => VaultFailure.storage,
      };
    }
  }

  static BiometricOutcome _outcome(Object? name) =>
      BiometricOutcome.values.asNameMap()[name] ?? BiometricOutcome.unavailable;

  static Map<String, Object?> _text(BiometricPromptText text) => {
    'title': text.title,
    'cancel': text.cancel,
  };

  @override
  Future<Uint8List?> read(String item) => _call('read', {'item': item});

  @override
  Future<void> write(String item, Uint8List bytes) =>
      _call<void>('write', {'item': item, 'bytes': bytes});

  @override
  Future<void> delete(String item) => _call<void>('delete', {'item': item});

  @override
  Future<bool> hasInstallMarker() async =>
      await _call<bool>('hasInstallMarker') ?? (throw VaultFailure.storage);

  @override
  Future<void> writeInstallMarker() => _call<void>('writeInstallMarker');

  @override
  Future<Duration> uptime() async => Duration(
    milliseconds: await _call<int>('uptime') ?? (throw VaultFailure.storage),
  );

  @override
  Future<BiometricState> biometricState() async =>
      BiometricState.values.asNameMap()[await _call<String>(
        'biometricState',
      )] ??
      BiometricState.unavailable;

  @override
  Future<BiometricOutcome> writeBiometric(
    Uint8List bytes,
    BiometricPromptText text,
  ) async => _outcome(
    await _call<String>('writeBiometric', {'bytes': bytes, ..._text(text)}),
  );

  @override
  Future<BiometricRead> readBiometric(BiometricPromptText text) async {
    final reply = await _call<Map<Object?, Object?>>(
      'readBiometric',
      _text(text),
    );
    final bytes = reply?['bytes'];
    return BiometricRead(
      _outcome(reply?['outcome']),
      bytes is Uint8List ? bytes : null,
    );
  }

  @override
  Future<void> deleteBiometric() => _call<void>('deleteBiometric');
}
