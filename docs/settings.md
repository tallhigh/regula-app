# Ayarlar

Ekran: `lib/features/settings/settings_screen.dart`. Tasarım: `Settings.png`, `Dark-Settings.png`.

## Neyin nerede saklandığı

| Ayar | Yer | Kapsam |
| --- | --- | --- |
| Tahminleri göster | Günlük, `show_predictions` | Günlük başına |
| Takip ettiklerim | Günlük, `tracking_topics` | Günlük başına |
| Dil, görünüm, haftanın ilk günü | `settings/language`, `settings/appearance`, `settings/week_start` | Cihaz |
| Günlük hatırlatma ve saati | `settings/reminder` | Cihaz (`docs/notifications.md`) |
| Plan | `lib/services/purchases` | Cihaz (`docs/entitlement.md`) |

- Cihaz ayarları kilit ekranında da geçerlidir ve iki günlükte aynıdır. Günlük başına ayrı değer iki günlüğü ayırt ettirirdi.
- Dosya tek kelime tutar, sağlık verisi değildir. Seçim kaldırılınca dosya silinir. Yazılamazsa eski seçim kalır ve ekran bunu söyler.
- Klasör, ilk kareden önce okunabilsin diye geçici klasörün yanından bulunur (`FileDeviceSettings.locate`). Yol `FileEntitlementStore.locate` ile aynı biçimdedir. Beklenen yapı yoksa hiçbir şey saklanmaz.
- Telefon kilitliyken iOS dosyayı açmazsa o açılışta varsayılan görünüm ve cihaz dili gelir.

## Tahminler

Tek kaynak `RegulaDatabase.readShowPredictions`. Bugün ve Takvim görünür olunca günlüğü yeniden okur. Widget (RG-24, RG-25) ve rapor (RG-26) aynı değeri okumalıdır.

## Sorun raporu

`problemReport` saf bir işlevdir. Yalnızca sürüm, derleme, platform, cihaz modeli ve hata izi alır. Günlüğe, kilide ve plana giden yolu yoktur, eklenmez.

`ErrorTrace` hatanın iletisine bakmaz, çünkü iletide not, etiket adı veya SQL olabilir. Yalnızca hata türünün adını ve kendi kodumuzdaki dosya ve satırı tutar, en çok 3 hata, yalnızca bellekte. İz, günlük kilitlenince ve yenisi açılınca boşalır (`lib/app/error_upkeep.dart`), yani bir günlüğün hatası ötekinin raporunda görünmez. `hemen` seçiliyken uygulamadan çıkınca da boşalır. Oturum, kasa, satın alma, kilit, gizlilik ve plan kodundan geçen hata hiç tutulmaz. Zaman ve sayı da yoktur.

Yayın derlemesi `--split-debug-info` veya `--obfuscate` ile yapılırsa iz okunamaz, dosya adları bulunmaz ve rapor `Hata izi: yok` der.

## Köprü bekleyen işler

`lib/services/outside.dart`. Bugünkü yanıt hep "yapılamıyor" olur, ekran düğmeyi kapalı gösterir ve nedenini yazar.

| Yöntem | Köprünün yapması gereken |
| --- | --- |
| `OutsideApps.canWriteMail()` | Bir e-posta uygulaması var mı. iOS: `canOpenURL` (`mailto`, `LSApplicationQueriesSchemes`). Android: `ACTION_SENDTO` için `resolveActivity` ve bildirimde `<queries>`. |
| `writeMail(subject:, body:)` | Destek adresine `mailto` taslağı açar. Metni değiştirmez, göndermez, panoya veya log'a yazmaz. Açılmadıysa `false`. Destek adresi köprünündür. |
| `canManageSubscription()` | Mağazanın abonelik sayfası açılabilir mi. |
| `manageSubscription()` | iOS: `AppStore.showManageSubscriptions`. Android: Play abonelik sayfası, mağaza uygulamasında. Uygulama kendisi ağa çıkmaz. |
| `PhoneInfo.model()` | iOS: `utsname.machine`. Android: `Build.MANUFACTURER` ve `Build.MODEL`. Telefona verilen ad ve kimlik verilmez. |

## İkinci günlük

- Satırlar iki günlükte aynıdır. Yalnızca etiket sayısı ve konular açık günlükten gelir.
- `Sahte PIN` satırı açık ya da kapalı yazmaz. Yanıt iki günlükte farklı olurdu.
- Karşılaştırma ekran okuyucu ağacını da kapsar: satırın hali ve dokunulabilirliği.
- `test/features/settings/two_diaries_test.dart` ve `problem_report_test.dart` bunu denetler.

## Taslak metinler

Hekim veya hukuk onayı bekleyen yerler `DraftText` ile gösterilir. Yayın derlemesinde taslak yerine `textNotReady` çıkar. Derleme kipi yalnızca `isReleaseProvider` ile okunur. Onaylı metin gelince `DraftText` kaldırılır.

## Sürüm

`app_version.dart` içinde sabittir, `pubspec.yaml` ile eşitliğini test denetler. `--build-name` ve `--build-number` ile verilen değer burada görünmez.
