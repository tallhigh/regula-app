# Günlük kayıt ekranı

Kod: `lib/features/log`. Tasarım: `Log` ve `Dark-Log`.

| Dosya | İçerik |
| --- | --- |
| `log_screen.dart` | Okuma, taslak, sorular, kaydetme, gün değişimi |
| `log_data.dart` | Saklanan gün, ekrandaki form ve ikisinin farkı (`LogChanges`) |
| `log_changes.dart` | Farkın tek işlemde yazılması, art arda ara kanama |
| `log_view.dart` | Görünüm. Bir şey saklamaz ve yazmaz. |
| `log_time.dart` | Alınma saati penceresi |

## Yalnızca fark yazılır

- Ekrandaki form bir kopyadır. Kaydet, formu değil saklanan günle arasındaki farkı yazar. Yazmadan önce gün yeniden okunur, dokunulmamış alan günlükteki halini korur.
- Fark yoksa hiçbir şey yazılmaz, boş `day_logs` satırı oluşmaz.
- Saklanan değerine dönen alanda hiç değişiklik yoktur, oraya hangi dokunuşlarla gelindiği önemsizdir. Ona bağlı değerler de saklandığı gibi kalır: kanamanın `notPeriod` işareti, etiketin süresi, "belirti yok" seçimi. Çıkarılıp aynen geri eklenen ilaç aynı kayıttır. Kural tek yerdedir: ekrandaki her değişiklik `LogChanges.between` ve `applyTo` içinden geçer. `net_change_test.dart` bunu rastgele dokunuşlarla sınar.
- Dokunulmamış alan `null` kalır. 0 ağrı bir kayıttır.
- Hepsi tek işlemdir, taslağın silinmesi de. Hata olursa ya da sorudan vazgeçilirse hiçbir şey yazılmaz.
- Kayıt yazıldıysa başarılıdır. Ardından gün okunamazsa kayıt hatası gösterilmez ve eski değişiklikler yeniden yazılmaz.
- Uykuda ilk artı 7 saatten başlar. Dokunulmadan bir şey kaydedilmez.

## Taslak

- Fark, son değişiklikten 300 ms sonra o günlüğün şifreli veritabanına yazılır: `settings` tablosu, `log_draft/<gün>` anahtarı. Uygulama öne ait olmaktan çıkarken (`inactive`, `hidden`), soru sorulmadan ve kaydetmeden önce beklemeden yazılır. Düz dosya ve `SharedPreferences` yoktur.
- `RegulaDatabase.close()` süren taslak yazımını bekler. Kapanış başladıktan sonra gelen taslak `DatabaseFailure` ile reddedilir. `session_test.dart` kilidi gerçek oturum ve iki günlükle sınar.
- Gün değişirken, ekran kapanırken ve Etiketler açılırken bekleyen yazım hemen yapılır. Net değişiklik kalmadıysa taslak silinir.
- Yazılamayan taslak sonraki değişiklikte, uygulamadan çıkarken ve dakikada bir yeniden denenir.
- Her değişiklik, yapıldığı andaki saklanan değerle birlikte tutulur. Günlükteki değer o zamandan beri değiştiyse taslağın o alanı uygulanmaz. Hiçbir alan uymuyorsa taslaktan söz edilmez. Bozuk ya da başka biçimdeki taslak sessizce atılır.
- Gün yeniden açılınca taslak forma gelir ve ekranda söylenir. Kaydedilince ya da silinince taslak kalkar.
- Taslak kayıt değildir. **Yedek, CSV ve otomatik silme görevleri** `log_draft/` anahtarlarını dışarıda bırakmalı, otomatik silme onları da silmelidir.

## Kanama

Kurallar ve sorular Bugün ekranınınkilerdir (`docs/today.md`). Sorulup sorulmayacağına kaydederken, günlüğün o anki haline bakılarak karar verilir. Bir uzun döngü yanıtı düşecekse ya da iki regl birleşecekse de sorulur. Hayır denirse form ve taslak kalır, günlüğe bir şey yazılmaz.

Ara kanama işaretli günde düzey değişirse işaret kalır ve yeniden sorulmaz. Kayıt kaldırılır ya da `Yok` olarak kaydedilirse düşer, sonraki kanamada sorulur. Kaydedene kadar yapılan ara dokunuşlar sayılmaz: Orta, kaldır, Yoğun ile Orta, Yoğun aynıdır.

Art arda en az iki gün ara kanama varsa ve hepsi leke değilse kayıttan sonra bir kez "bunlar regl mi" diye sorulur. Evet denirse günler regl kurallarından yeniden geçer. Bu sırada bir şey kaybolacaksa ya da başka bir regle bağlanacaklarsa bütün günler için tek soru daha çıkar. Hayır yanıtı `in_between_answered` ayarında, dizinin ilk günüyle saklanır. Yalnız son hayır tutulur.

## Belirtiler

- Açık etiketler ekran sırasıyla durur. Kapalı etiket yalnızca o gün kaydı varsa görünür. Belirti gruplarının adı yazılmaz: `PCOS` gibi bir başlık kişi hakkında bir şey söyler gibi okunur. Tetikleyiciler ayrı durur, belirti değildir.
- "Belirti yok" etiketli günde seçilirse kalkacak belirtiler gösterilip sorulur. Tetikleyiciler kalır.
- `Düzenle` Etiketler ekranını açar. Dönünce liste yeniden okunur, kaydedilmemiş değişiklikler kalır.
- Migren gibi etiketlerin süresi bu ekranda girilmez, yazılmış süre korunur.

## İlaç

- Aynı ad, doz ve tür tek ilaçtır. Son kaydı silinen ilaç da silinir, yanlış yazılan ad kalmaz.
- Son 30 günün ilaçları anahtarla hazır durur (en çok 4). Yazarken daha önce yazılanlar önerilir.
- Saat yereldir. Bugün için şimdiki saatle, başka gün için boş gelir. Doz için öneri yoktur.
- Ad ve doz log, hata ve `toString` metnine girmez.

## Gün

- Gelecek gün açılmaz. Saat geri alındıysa ileri tarihli eski kayıt açılır ve değiştirilebilir. Oradan geri gidilen gün de bugünden sonraysa ve kaydı yoksa bugün açılır.
- Gece yarısı geçince değişiklik yoksa ekran yeni güne geçer. Varsa günde kalır ve kaydetmeden önce hangi güne yazılacağını sorar.
