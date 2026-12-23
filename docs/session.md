# Günlük oturumu

Kod: `lib/services/session`, `lib/app/{router,session_scope,privacy_cover}.dart`. Yerel katman: `AppShell.swift`, `SceneDelegate.swift`, `AppShell.kt`, `MainActivity.kt`. Kasa: `docs/key-vault.md`.

## Durumlar

`sessionProvider` dört durumdan birini verir: `SessionStarting`, `SessionLocked`, `SessionOpen`, `SessionFailed`. Uygulama PIN varsa her açılışta kilitli başlar.

Kilit ekranı `SessionController` üzerinden `unlockWithPin`, `unlockWithBiometrics`, `biometricState` ve `remainingWait` kullanır. `SessionFailed` için `start()` yeniden dener, uygulama öne gelince de denenir.

## Günlüğe bağlı sağlayıcılar

- Günlük yalnızca `diaryProvider` ile okunur. Onu izleyen her sağlayıcı `dependencies: [diaryProvider]` yazar. Yazmayan sağlayıcı ilk okumada hata verir.
- `SessionScope` her açılışta yeni bir `ProviderScope` kurar. Yalnızca oturumu izlemek yetmez: Riverpod yeniden kurulan bir `FutureProvider` için eski değeri `AsyncValue.value` içinde taşır, yani bir günlüğün verisi ötekinde görünürdü.
- Her açılışta ve kilitte yeni bir `GoRouter` kurulur. Kilitliyken günlük ekranları yol tablosunda yoktur. Geri yığını, diyalog, alt sayfa, klavye ve yazılmamış taslak eski gezginle birlikte gider.
- Günlük ekranları `diaryRoutesProvider`, kilit ekranı `lockedRoutesProvider` listesine eklenir.

## Hangi günlüğün açık olduğu

Oturum bunu söylemez. Gizlilik ve ayar ekranları yalnızca `privacyControlsProvider` kullanır, örneğin `hasOtherPin()` ikinci günlükte `false` döner ve satır `Kapalı` yazar. `role_access_test.dart` arayüz klasörlerinden role, kasaya ve veritabanı açmaya erişimi engeller.

## Kilitlenme

- Seçenekler: hemen (varsayılan), 1 dakika, 5 dakika. Süre arka plana geçince başlar.
- Ayar cihaz düzeyindedir (`settings/lock_timeout`), çünkü kilitliyken okunur. Günlük başına ayrı değer iki günlüğü birbirinden ayırırdı. Okunamazsa `hemen` geçerlidir.
- Süreyi platform tutar, uyku dahil ve değiştirilemeyen saatle: Android `elapsedRealtime`, iOS `CLOCK_MONOTONIC_RAW`. Süre öğrenilemezse uygulama kilitlenir.
- Kilitlenince kasa oturumu ve anahtar baytları hemen sıfırlanır, veritabanı ve onu çalıştıran isolate kapanır. O anda süren kayıt ya bütün olarak yazılır ya da hiç yazılmaz.
- PIN yoksa kilit yoktur, örtü yine vardır.

| Olay | Flutter durumu | Sonuç |
| --- | --- | --- |
| Face ID, izin sorusu, bildirim perdesi, denetim merkezi | `inactive` | Yalnızca örtü |
| Ana ekrana ya da başka uygulamaya geçiş, ekranın kapanması | `paused` | Örtü ve kilit süresi |
| Android'de tam ekran sistem penceresi (dosya seçici, paylaşım) | `paused` | Örtü ve kilit süresi |

Son satır yedek ve CSV görevini etkiler: `hemen` seçiliyken dosya seçici açılınca günlük kilitlenir.

## Önizleme

- iOS: `sceneWillResignActive` anında düz arka plan renginde bir pencere her şeyin üstüne gelir. Arka planda klavye de kapatılır.
- Android: `FLAG_SECURE` hep açıktır. Son uygulamalarda boş görünüm verir, ekran görüntüsünü ve yansıtmayı da engeller. **Karar bekliyor:** `setRecentsScreenshotEnabled(false)` yalnızca önizlemeyi gizler ve ekran görüntüsüne izin verir, ama Android 13 (API 33) ister. Eski sürümlerde `FLAG_SECURE` yine gerekir.
- İki platformda da Flutter örtüsü, dönüşte oturum karar verene kadar kalır. Böylece süresi dolmuş bir günlük bir an bile görünmez.
- Örtü her günlükte aynıdır ve metin taşımaz.

## Dosyalar

`diary/0.db` ve `diary/1.db`. Ad, kasadaki rastgele yuva numarasıdır.

- İki dosya da ilk açılışta oluşur, ikinci PIN kurulmasa da. Dosya sayısı herkeste aynıdır. Eksik olanı asıl günlük açılınca tamamlar.
- `appDataExists`: `diary` klasöründe herhangi bir şey varsa `true`. Klasör listelenerek bakılır, çünkü `existsSync` okuma hatasında da "yok" der ve iOS'ta kasa silinebilirdi. Listeleme hatası açılışı durdurur.
- İkinci günlük konu seçilmemiş varsayılan etiketlerle kurulur. Asıl günlüğün konuları kopyalanmaz, bu bilgi sızdırırdı. Karşılama da gösterilmez, PIN'den hemen sonra gelen karşılama ikinci günlüğü belli ederdi.

## Tüm verileri sil

- `eraseData()` açık günlüğü siler ve boş olarak yeniden açar. İkinci günlükte başka hiçbir dosyaya ve kasaya dokunmaz.
- Asıl günlükte iki günlük de silinir. **Karar bekliyor.**
- PIN, anahtar, kilit süresi ve yetki iki durumda da kalır. Kasada anahtarları yenileyen bir yöntem yoktur. `Delete-All` tasarımındaki "PIN ve şifreleme anahtarı silinir" metni bu yüzden bugün doğru değildir.
- Silme `erasing` dosyasına yazılınca kesinleşir. Uygulama yarıda kapanırsa sonraki açılış dosyaları siler, ilgili günlük açılınca boş hâli kurulur.
- Adı yuva numarasıyla başlayan her dosya (`-journal`, `-wal`, `-shm`) silinir. Flash bellekte kalan eski sayfalar şifrelidir ama anahtar değişmediği için kriptografik silme değildir.

## Pano

Uygulama panoya bir şey yazmaz. Kullanıcının metin alanından kendi kopyaladığı metin kilitlenince silinmez.

## Bildirim ve widget için kural

Bu özellikler henüz yok. Eklendiklerinde:

- Veritabanını, anahtarı ve oturumu okumazlar. Bildirim metni sabittir ve günlük bilgisi taşımaz.
- Widget'a bilgiyi yalnızca açık asıl günlük yazabilir. İkinci günlük açıkken widget değişmez, silinmez ve yenilenmez, çünkü her fark iki günlüğü bağlar.
- İkinci PIN kuruluysa widget döngü bilgisi göstermez. Yoksa ikinci günlük boşken widget gerçek bilgiyi gösterirdi.
- Kilitliyken içerik göstermezler.
- Dokununca uygulama açılır ve kilit geçerlidir.

## Kalan farklar

- Dosya boyu ve değişme tarihi: dolu günlük büyüktür. Dosyalara erişebilen biri görür.
- İkinci PIN kaldırılıp yeniden kurulursa ikinci günlük eski içeriğiyle açılır.
- Kilit süresi ve yetki ortaktır, ikinci günlükten değiştirilen süre asıl günlükte de geçerlidir.
- Uygulama güncellemesinden sonraki ilk açılışta yeni etiketler yazılır, o açılış biraz uzun sürer. İki günlükte aynıdır.
- Anahtarın SQL metnine çevrilmiş kopyası veritabanı isolate'inin belleğinde kalır ve kilitlenince isolate ile gider. Dart metni sıfırlanamaz.
