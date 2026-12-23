# Gerçek cihaz denemeleri

Testler cihazdaki kasayı siler. Kişisel veri olan kurulumda çalıştırılmaz. `<cihaz>` için `fvm flutter devices`.

## Argon2id süresi, bu makinede

`fvm flutter test test/services/key_vault/kdf_benchmark.dart`. Adı `_test.dart` ile bitmediği için olağan test koşusuna girmez. Her türetme 64 MiB, ikisi birlikte 128 MiB kullanır. Başka ağır iş çalışırken koşma. Cihazda aynı ölçüm `key_vault_test.dart` içindedir.

## Anahtar kasası, iOS

1. `fvm flutter test integration_test/key_vault_test.dart -d <cihaz>`. Beklenen: geçer. `64 MiB, 3 tur` satırındaki "ikisi birlikte" süresini yaz, hedef yaklaşık 300 ms.
2. `fvm flutter test integration_test/key_vault_restart_test.dart -d <cihaz>` komutunu iki kez çalıştır. Beklenen: önce `ADIM 1`, sonra `ADIM 3`.
3. `fvm flutter run -d <cihaz> -t integration_test/key_vault_restart_test.dart`. Beklenen: `ADIM 1`.
4. Telefonu yeniden başlat, kilidini aç, 3. adımı yinele. Beklenen: `ADIM 2`.
5. Face ID kayıtlıyken `fvm flutter run -d <cihaz> -t integration_test/key_vault_biometric_test.dart`. Beklenen: izin metni telefonun dilinde, pencerede parola düğmesi yok, `Açma: done`.
6. Aynı komutta yüzü iki kez tanıtma. Beklenen: parola sorulmaz, sonuç `cancelled`, `lockedOut` ya da `unavailable`.
7. Ayarlar'dan Face ID'yi sıfırla, yüzü yeniden kaydet, 5. adımı yinele. Beklenen: `Açma: invalidated`, `Sonraki durum: available`.

## Anahtar kasası, Android

1. iOS 1. adımı yap. Süreyi ve modeli yaz.
2. `fvm flutter run -d <cihaz> -t integration_test/key_vault_restart_test.dart`. Beklenen: `ADIM 1`. Telefonu yeniden başlat, yinele. Beklenen: `ADIM 2`.
3. Uygulamayı sil, yinele. Beklenen: `ADIM 1`.
4. Parmak kayıtlıyken `fvm flutter run -d <cihaz> -t integration_test/key_vault_biometric_test.dart`. Beklenen: `Kurma: done`, `Açma: done`, pencerede cihaz PIN'i seçeneği yok.
5. Yeni bir parmak ekle, yinele. Beklenen: `Açma: invalidated`.
6. StrongBox olan bir cihazda (örneğin Pixel) 1. adımı yinele. Beklenen: geçer.
7. Android 9-14 arası bir cihazda ekran kilidini kaldır, 2. adımı yinele. Beklenen: `ADIM 2`.
