# Karşılama

Kod: `lib/features/onboarding`, `lib/app/onboarding.dart`, `lib/services/onboarding/onboarding_store.dart`. PIN kuralları: `lib/domain/pin_rules.dart`. Tasarım: `Onboarding-1` ile `Onboarding-4` arası.

## Adımlar

| Adım | Ne yazılır | Nereye |
| --- | --- | --- |
| `intro` | Hiçbir şey | |
| `topics` | Seçilen konular ve açtıkları etiketler (`chooseWelcomeTopics`) | Şifreli günlük |
| `lastPeriod` | Bir günlük regl (`addPeriod(gün, gün)`), tahmin tercihi (`show_predictions`) | Şifreli günlük |
| `lock` | PIN, istenirse yüz ya da parmak izi | Kasa |

- Konu seçmeden, tarih vermeden ve PIN koymadan geçilebilir. PIN yoksa da günlük şifrelidir.
- Reglin ne kadar sürdüğü sorulmaz. Yalnızca ilk günü yazılır, kullanıcı sonra düzeltir.
- `Hatırlamıyorum` bu adımda daha önce yazılmış regli siler. Tahmin tercihi yine saklanır.
- Kolay PIN uyarılır, engellenmez.
- Yüz ya da parmak izi kapalı başlar. Sistem penceresi PIN kurulduktan sonra ve yalnızca kullanıcı açtıysa gelir.

## Adımın saklanması

`settings/onboarding` dosyası yalnızca adımın adını ya da `done` sözcüğünü taşır. Şifresizdir, bu yüzden konu, tarih, PIN ve tahmin tercihi oraya yazılmaz. Dosya cihaz için tektir, günlük başına değildir.

| Dosya | Oturum | Sonuç |
| --- | --- | --- |
| Adım adı | Açık | O adım açılır |
| Herhangi biri | Kilitli | `done` yazılır. PIN varsa karşılama bitmiştir |
| Yok | Açık, günlük boş | İlk açılış, `intro` yazılır |
| Yok | Açık, günlükte kayıt var | Dosya kaybolmuştur. `done` yazılır, karşılama gösterilmez |
| Okunamıyor ya da bozuk | | `done` sayılır |
| Yazılamıyor (disk dolu) | | Karşılama bu açılışta gösterilmez |

Yazma sırası: önce günlük, sonra adım. Arada kapanan uygulama aynı adımı yeniden sorar ve yazılmış yanıtı seçili gösterir. PIN ise `done` yazılmadan önce kurulur. Arada kapanırsa uygulama kilitli açılır ve kilit karşılamayı bitirir.

## Yükleme

Depoyu `load(uygulama klasörü)` yükler. Bunu oturum açılışta, PIN'den önce çağırır. Çağrılmadan depo `unread` kalır ve karşılama görünmez.
