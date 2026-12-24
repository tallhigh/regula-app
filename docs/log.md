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
- Dokunulmamış alan `null` kalır. 0 ağrı bir kayıttır.
- Hepsi tek işlemdir. Hata olursa ya da soruya hayır denirse hiçbir şey yazılmaz.
- Uykuda ilk artı 7 saatten başlar. Dokunulmadan bir şey kaydedilmez.

## Taslak

- Fark, son değişiklikten 300 ms sonra o günlüğün şifreli veritabanına yazılır: `settings` tablosu, `log_draft/<gün>` anahtarı. Uygulama öne ait olmaktan çıkarken (`inactive`, `hidden`), soru sorulmadan ve kaydetmeden önce beklemeden yazılır. Düz dosya ve `SharedPreferences` yoktur.
- Kilitlenme günlüğü sırayla kapatır, daha önce verilen yazma kapanmadan biter. `session_test.dart` bunu gerçek oturum ve iki günlükle sınar.
- Gün yeniden açılınca taslak forma gelir ve ekranda söylenir. Kaydedilince ya da silinince taslak kalkar.
- Taslak kayıt değildir. **Yedek, CSV ve otomatik silme görevleri** `log_draft/` anahtarlarını dışarıda bırakmalı, otomatik silme onları da silmelidir.

## Kanama

Kurallar ve sorular Bugün ekranınınkilerdir (`docs/today.md`).

Art arda en az iki gün ara kanama varsa ve hepsi leke değilse kayıttan sonra bir kez "bunlar regl mi" diye sorulur. Evet denirse günler regl kurallarından yeniden geçer. Hayır yanıtı `in_between_answered` ayarında, dizinin ilk günüyle saklanır. Yalnız son yanıt tutulur.

## Belirtiler

- Açık etiketler ekran sırasıyla durur. Kapalı etiket yalnızca o gün kaydı varsa görünür. Belirti gruplarının adı yazılmaz: `PCOS` gibi bir başlık kişi hakkında bir şey söyler gibi okunur. Tetikleyiciler ayrı durur, belirti değildir.
- "Belirti yok" etiketli günde seçilirse kalkacak belirtiler gösterilip sorulur. Tetikleyiciler kalır.
- Migren gibi etiketlerin süresi bu ekranda girilmez, yazılmış süre korunur.

## İlaç

- Aynı ad, doz ve tür tek ilaçtır. Son kaydı silinen ilaç da silinir, yanlış yazılan ad kalmaz.
- Son 30 günün ilaçları anahtarla hazır durur (en çok 4). Yazarken daha önce yazılanlar önerilir.
- Saat yereldir. Bugün için şimdiki saatle, başka gün için boş gelir. Doz için öneri yoktur.
- Ad ve doz log, hata ve `toString` metnine girmez.

## Gün

- Gelecek gün açılmaz. Saat geri alındıysa ileri tarihli eski kayıt açılır ve değiştirilebilir.
- Gece yarısı geçince değişiklik yoksa ekran yeni güne geçer. Varsa günde kalır ve kaydetmeden önce hangi güne yazılacağını sorar.
