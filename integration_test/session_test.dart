import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/services/app_shell.dart';
import 'package:regula/services/key_vault/key_vault.dart';
import 'package:regula/services/key_vault/secure_store.dart';
import 'package:regula/services/key_vault/vault_crypto.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/services/session/session_controller.dart';

import '../test/data/month_read_benchmark_test.dart' show fillTenYears;
import '../test/services/key_vault/support.dart' show pin;

/// İki PIN'in açılış süresi, gerçek kasa ve gerçek Argon2id ayarıyla. Cihazdaki
/// kasayı ve günlükleri siler, kişisel veri olan kurulumda çalıştırılmaz.
///
///     fvm flutter test integration_test/session_test.dart -d <cihaz>
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const store = PlatformSecureStore();
  const own = '739154';
  const other = '620485';

  Future<void> clean() async {
    await store.deleteBiometric();
    await store.delete(StoreItem.vault);
    await store.delete(StoreItem.attempts);
    final folder = Directory('${(await appDataDirectory()).path}/diary');
    if (folder.existsSync()) folder.deleteSync(recursive: true);
  }

  test('iki PIN aynı sürede açar', timeout: const Timeout.factor(20), () async {
    await clean();
    addTearDown(clean);
    final container = ProviderContainer(
      overrides: [
        sessionDeviceProvider.overrideWithValue(
          SessionDevice(
            openVault: () async => KeyVault.forTesting(
              store: store,
              crypto: await VaultCrypto.load(),
            ),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    final session = container.read(sessionControllerProvider.notifier);
    while (container.read(sessionProvider) is SessionStarting) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    final diary = (container.read(sessionProvider) as SessionOpen).diary;
    await fillTenYears(diary);
    await diary.setUpLabels({TrackingTopic.migraine});
    expect(await session.setPin(pin(own)), isA<ChangeDone>());
    expect(await session.setOtherPin(pin(other)), isA<ChangeDone>());
    session.lock();

    final times = {own: <int>[], other: <int>[]};
    for (var i = 0; i < 15; i++) {
      for (final digits in i.isEven ? [own, other] : [other, own]) {
        final watch = Stopwatch()..start();
        expect(await session.unlockWithPin(pin(digits)), isA<UnlockDone>());
        final open = container.read(sessionProvider) as SessionOpen;
        await open.diary.readMonth(2026, 12);
        times[digits]!.add(watch.elapsedMilliseconds);
        session.lock();
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    }
    final [full, empty] = [for (final t in times.values) (t..sort())[7]];
    debugPrint('Dolu günlük ortanca $full ms, hepsi ${times[own]}');
    debugPrint('Boş günlük ortanca $empty ms, hepsi ${times[other]}');
    debugPrint('Fark ${(full - empty).abs()} ms, sınır 100 ms');
    expect((full - empty).abs(), lessThan(100));
  });

  test('arka plana hiç geçilmediyse süre yoktur', () async {
    expect(await takeBackgroundTime(), isNull);
  });
}
