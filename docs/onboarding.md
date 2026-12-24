# Karşılama

Kod: `lib/features/onboarding`, `lib/app/onboarding.dart`, `lib/services/onboarding/onboarding_store.dart`. PIN kuralları: `lib/domain/pin_rules.dart`. Tasarım: `Onboarding-1` ile `Onboarding-4` arası.

## Adımlar

| Adım | Ne yazılır | Nereye |
| --- | --- | --- |
| `intro` | Hiçbir şey | |
| `topics` | Seçilen konular ve açtıkları etiketler (`chooseWelcomeTopics`) | Şifreli günlük |
| `lastPeriod` | Bir günlük regl, tahmin tercihi (`show_predictions`), `saveWelcomePeriod` ile | Şifreli günlük |
| `lock` | PIN, istenirse yüz ya da parmak izi | Kasa |

- Konu seçmeden, tarih vermeden ve PIN koymadan geçilebilir. PIN yoksa da günlük şifrelidir.
- Reglin ne kadar sürdüğü sorulmaz. Yalnızca ilk günü yazılır, kullanıcı sonra düzeltir.
- `Hatırlamıyorum` bu adımda daha önce yazılmış regli siler. Tahmin tercihi yine saklanır.
- Kolay PIN uyarılır, engellenmez.
- Yüz ya da parmak izi kapalı başlar. Sistem penceresi PIN kurulduktan sonra ve yalnızca kullanıcı açtıysa gelir.

## Adımın saklanması

`settings/onboarding` dosyası yalnızca adımın adını ya da `done` sözcüğünü taşır. Şifresizdir, bu yüzden konu, tarih, PIN ve tahmin tercihi oraya yazılmaz. Dosya cihaz için tektir, günlük başına değildir.

Açılışta ne olduğu:

| Dosya | Oturum | Sonuç |
| --- | --- | --- |
| Adım adı | Açık, günlük karşılamaya açık | O adım açılır |
| Adım adı | Açık, günlük karşılamaya kapalı | `done` yazılır, Bugün açılır |
| Herhangi biri | Kilitli | `done` yazılır. PIN varsa karşılama bitmiştir |
| Yok | Açık, günlük boş | İlk açılış. Günlük karşılamaya açılır, `intro` yazılır |
| Yok | Açık, günlükte kayıt var | Dosya kaybolmuştur. `done` yazılır, Bugün açılır |
| Okunamıyor ya da bozuk | | `done` sayılır |

Yazma başarısız olursa:

| Ne yazılamadı | Bu açılış | Sonraki açılış |
| --- | --- | --- |
| `intro` | Karşılama gösterilmez | Günlük hâlâ boşsa karşılama baştan başlar |
| Bir adım | Adımda kalınır, `Kaydedilemedi` yazısı çıkar | Aynı adım |
| `done` | Bugün açılır, dosya silinir | Günlükte kayıt varsa Bugün, günlük boşsa karşılama baştan |
| `done`, dosya da silinemedi | Bugün açılır | Dosyada eski adım durur, ama günlük karşılamaya kapalıdır: Bugün |

Yazma sırası: önce günlük, sonra adım. Arada kapanan uygulama aynı adımı yeniden sorar ve yazılmış yanıtı seçili gösterir. PIN ise `done` yazılmadan önce kurulur. Arada kapanırsa uygulama kilitli açılır ve kilit karşılamayı bitirir.

## Günlüğün korunması

Karşılama yalnızca kendi yazdığını değiştirebilir. Bunu adım dosyası değil, günlüğün kendisi söyler: `RegulaDatabase.isWelcomeOpen`.

- Yeni günlüğe şifreli ayarlarda `welcome` işareti konur ve karşılama bitince silinir. İşaret yoksa günlük kapalıdır. Bitmiş günlükte iz kalmaz, bu yüzden iki günlük aynı görünür.
- İşaret silinememiş olsa bile şunlardan biri günlüğü kapatır: gün kaydı, özel etiket, ilaç, uzun döngü yanıtı, birden çok regl, bir günden uzun, notlu ya da tahmin dışı regl.
- Koşul iki yazma yönteminin (`chooseWelcomeTopics`, `saveWelcomePeriod`) içinde, yazmayla aynı işlemdedir. Ekranlar ayrıca denetlemez. `lib/app/onboarding.dart` aynı soruyu adım açılmadan sorar.
- Reddedilen adım karşılamayı bitirir ve Bugün açılır. Kullanılan bir günlükte sorulacak bir şey kalmamıştır.

## Yedekten geri yükleme

`intro` adımındaki `Yedekten geri yükle` ortak ekranı açar (`docs/backup-screens.md`). Geri yükleme `welcome` işaretini siler, `Tamam` karşılamayı bitirir ve Bugün açılır. Kalan adımlar sorulmaz: konular ve regller dosyadan gelir. PIN sorulmamış olur, Ayarlar'dan kurulur. Uygulama `Tamam`dan önce kapanırsa günlük karşılamaya kapalı olduğu için yine Bugün açılır.

## Bilinen davranışlar

- `Devam` ya da `Hatırlamıyorum` denmeden geri gidilirse o adımda değiştirilen seçim saklanmaz. Onaylanmamış bir regl tarihi günlüğe yazılmaz.
- Takvim hücresi 48 yüksekliktedir. Yedi sütun olduğu için genişliği 320 genişlikteki telefonda 40, 390 genişlikte 44,9 olur.

## Yükleme

Oturum açılışta, PIN'den önce `load(uygulama klasörü)` çağırır. O ana kadar depo `unread` kalır ve karşılama görünmez. Oturum yeniden başlarsa (yeniden deneme, kilitliyken kaldırılan PIN) dosya yeniden okunmaz, çünkü bellekteki durum daha yenidir.
