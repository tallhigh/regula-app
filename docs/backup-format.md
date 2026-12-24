# Yedek dosyası ve CSV

Kod: `lib/services/backup`, `lib/domain/{backup_rules,diary_content,diary_merge}.dart`. Veritabanı yöntemleri: `RegulaDatabase.readContent` ve `changeContent`.

Yedek, geri yükleme ve CSV her zaman ücretsizdir. Bu dosyalar yetkiyi içe aktarmaz. Servis yalnızca bayt alır ve bayt verir. Dosya yazmaz, dosya seçmez, paylaşım açmaz. Ekranlar ve dosya geçidi: `docs/backup-screens.md`.

## Dosya düzeni, sürüm 1

Sayılar işaretsizdir ve büyük uçludur (big endian).

| Yer | Boy | İçerik |
| --- | --- | --- |
| 0 | 8 | İmza: `52 45 47 55 4C 41 1A 0A` (`REGULA` ve iki denetim baytı) |
| 8 | 2 | Biçim sürümü: 1 |
| 10 | 1 | Anahtar türetme: 1 = Argon2id 1.3, paralellik 1 |
| 11 | 1 | Şifre: 1 = XChaCha20-Poly1305 (IETF) |
| 12 | 4 | Argon2id tur sayısı |
| 16 | 4 | Argon2id belleği, KiB |
| 20 | 16 | Tuz, rastgele |
| 36 | 24 | Nonce, rastgele |
| 60 | 4 | Şifreli içeriğin boyu, 16 baytlık doğrulama etiketi dahil |
| 64 | n | Şifreli içerik |
| 64 + n | 32 | Kendinden önceki bütün baytların BLAKE2b-256 özeti |

- Anahtar doğrudan `Argon2id(parola, tuz)` çıktısıdır, 32 bayttır. Her dosyanın tuzu ayrı ve anahtarın tek işi bu dosya olduğu için HKDF gerekmez.
- 64 baytlık başlığın tamamı ek veridir (AAD). Başlığı değişen dosya açılmaz.
- **Özet gizlilik ya da güvenlik sağlamaz.** Anahtarsızdır ve yalnızca herkesin gördüğü baytları kapsar. Tek işi bozuk dosyayı yanlış paroladan ayırmaktır. Kötü niyetli değişikliği şifrenin kendi doğrulaması yakalar.
- Sonraki her sürüm imzayı, sürümün yerini ve sondaki özeti aynen korumalıdır. Eski uygulama yeni dosyayı bozuk dosyadan böyle ayırır.

## AES-256-GCM neden kullanılmadı

Görev AES-256-GCM ister. libsodium onu yalnızca donanım desteği olan işlemcide verir. Desteksiz telefonda yedek açılamazdı ve iki platform arasında taşıma güvenceye bağlanamazdı. Başka bir kripto paketi eklemek ya da şifreyi elle yazmak kural dışıdır. XChaCha20-Poly1305 her işlemcide çalışır, kasa da onu kullanır. 24 baytlık nonce rastgele seçilebilir. **Karar:** onaylandı.

## Argon2id

Yeni yedek: 3 tur, 64 MiB, kasayla aynı (`BackupKdf.standard`). Tek türetme yapılır.

Okurken kabul edilen: 2 ile 10 tur, 19 ile 64 MiB (`BackupLimits`). Üst sınır, kötü niyetli dosyanın gigabaytlarca bellek istemesini engeller. Alt sınır OWASP'ın alt sınırıdır. Varsayılan yükseltilirse sınır da yükseltilmelidir, eski sürüm o dosyaya "ayar sınır dışı" der.

## Parola

- En az 8 Unicode kod noktası. Ekran ve servis aynı işlevi kullanır: `isBackupPasswordLongEnough`.
- UTF-8 baytı olarak alınır. Servis onu libsodium belleğine taşır ve verilen baytları her durumda sıfırlar. Hiçbir yere yazılmaz.
- Sıfırlanamayanlar: metin alanındaki Dart `String`, çöp toplayıcının taşıdığı kopyalar, çözülen JSON'un metin parçaları.
- Unicode normalleştirmesi yapılmaz, çünkü paket gerekir. Aynı görünen iki yazım (`é` ile `e` + U+0301) farklı paroladır.

## İçerik

Şifrelenen, UTF-8 JSON'dur. Boş alan yazılmaz: eksik alan ve `null` "kayıt yok" demektir, 0 ise sıfırdır.

| Alan | İçerik |
| --- | --- |
| `schema` | Veri şeması sürümü. `RegulaDatabase.schemaVersion` ile aynıdır, testle sabittir |
| `settings` | Aşağıdaki izin listesi |
| `labels` | Hazır etiket `key`, özel etiket `name` ile. `group`, `kind`, `enabled`, `position` |
| `medications` | `name`, `dose`, `kind`, `enabled` |
| `entries` | Elle girilen regl aralıkları |
| `days` | `day`, `editedAt`, `log` (`bleeding`, `notPeriod`, `pain`, `mood`, `sleepMinutes`, `noSymptoms`, `note`), `entry` (elle işaretin aralığı), `labels`, `medications` |
| `periods` | `start`, `end`, `excluded`, `note` |
| `answers` | Uzun döngü yanıtları: `start`, `nextStart`, `answer` |

Listeler birbirini sırayla gösterir (`"label": 3`). Satır numaraları yazılmaz, çünkü aralarındaki boşluk bir şeyin silindiğini söylerdi. Etiket ve ilaçların eklenme sırası korunur.

Ayar izin listesi (`DiarySettings.all`):

| Anahtar | İçerik |
| --- | --- |
| `tracking_topics` | Seçilen konular |
| `label_order` | Hazır etiketlerin sırası |
| `show_predictions` | Tahminler kapalıysa `off` |

Listede olmayan anahtar dosyaya girmez: `log_draft/...` (kaydedilmemiş taslak), `welcome` ve ileride eklenecekler. Yeni ayar eklerken bu listeye girip girmeyeceğine karar verilir.

Dosyada bulunmayanlar: günlüğün kimliği ya da yuvası, PIN, kasa, başka bir günlük, abonelik ve deneme süresi, bildirim ayarları, kilit süresi, silinmiş kayıtların izi. Dosya boyu kaydın miktarını kabaca belli eder.

Dosya en çok 32 MiB olabilir (`BackupLimits.maxFileBytes`). Her günü dolu 5 yıllık günlük yaklaşık 415 KB'dir. Büyük dosya, özet ve Argon2id çalışmadan reddedilir. Bu boyu aşacak yedek de oluşturulmaz, çünkü geri yüklenemezdi. Dosya seçen kod aynı sınırı dosyayı belleğe almadan önce uygulamalıdır.

Yedek oluşturulurken içerik bir kez geri okunur. Kendi kurallarına uymuyorsa dosya verilmez (`diaryNotReadable`), çünkü sorun ancak telefon kaybolunca fark edilirdi.

## Doğrulama

Hepsi veritabanına yazmadan önce biter: tür, aralık, tarih, tekrar, listeler arası başvuru, tablo kısıtları, etiketin türüne uyan değerler, özel etiket adı kuralları, çakışan aralıklar ve "belirti yok" ile belirti etiketinin aynı günde olmaması.

- **Bilinmeyen alan reddedilir**, hata "yeni sürüm"dür. Doğrulanmış bir dosyada tanınmayan alanı ancak yeni sürüm yazmış olabilir. Yok saymak veriyi sessizce kaybettirirdi. Bu yüzden yeni alan, ayar ya da değer ekleyen görev şema sürümünü yükseltmelidir.
- Bilinmeyen hazır etiket anahtarı kabul edilir ve saklanır. Katalog şema sürümü yükselmeden büyür (`docs/labels.md`).
- Bu kurallardan biri (örneğin özel etiket adı) ileride sıkılaşırsa eski yedek açılmaz olur. Sıkılaştıran görev eski şemayı okurken dönüştürmelidir.
- Regl aralıkları günlerden yeniden hesaplanır. Dosyadaki regllerden yalnızca not ve `Tahmine katma` alınır.

## Hatalar

`BackupFailure`. Hiçbiri ayrıntı taşımaz. Hepsinden sonra günlük eskisi gibidir.

| Hata | Ne zaman |
| --- | --- |
| `notABackup` | İmza yok |
| `truncated` | Dosya başlığın söylediğinden kısa ya da boş |
| `damaged` | Özet tutmuyor, başlık tanınmıyor ya da içerik bir kurala uymuyor |
| `newerVersion` | Özet tutuyor, biçim ya da şema yeni |
| `settingsOutOfRange` | Argon2id ayarı sınır dışında |
| `wrongPassword` | Dosya sağlam ama parola açmıyor |
| `passwordTooShort` | Yalnızca oluştururken |
| `tooLarge` | Dosya 32 MiB'tan büyük, ya da oluşturulacak yedek öyle olurdu |
| `outOfMemory` | Türetme için bellek yetmedi, yeniden denenebilir |
| `diaryNotReadable` | Yalnızca oluştururken |

Ayrılamayan durumlar:

- İmzanın kendisi bozulduysa dosya "bu uygulamanın dosyası değil" görünür.
- Yalnızca boy alanı bozulup büyüdüyse dosya "kesik" görünür.
- Yeni biçimli bir dosya kesildiyse "bozuk" görünür.
- Biri dosyayı değiştirip özeti de yeniden hesapladıysa "yanlış parola" görünür.

`check(dosya)` parolasız anlaşılabilen her hatayı parola sorulmadan verir.

## Geri yükleme

`open` dosyayı çözer ve doğrular, `restore` tek işlemde yazar. Uygulama kapanırsa ya da yazma hata verirse eski kayıtlar durur. Bütün satırlar yeni numara alır, bu yüzden ekranlar her şeyi yeniden okumalıdır.

İki kipte de kaydedilmemiş taslaklar (`log_draft/`) silinir. Eski bir taslak geri yüklenen günün üstüne yazabilirdi.

**Yerine koy:** açık günlüğün bütün kayıtları ve ayarları silinir. Dosyadakiler yazılır.

`RegulaDatabase.hasEntries()` günlükte kullanıcının girdiği bir şey olup olmadığını söyler: gün kaydı, etiket, ilaç, regl, özel etiket. Karşılamada girilen regl sayılır, seçilen konular ve hazır etiketler sayılmaz. Yanıt hayırsa ekran sormadan "yerine koy" kullanabilir.

**Birleştir**

**Karar:** görevdeki "aynı gün iki yerde varsa en son düzenlenen kalır" kuralı günün parçalarına uygulanır. Gün bütün olarak alınsaydı, yeni telefonda yalnızca ruh hali girilen bir gün eski yedekteki notu ve ağrıyı silerdi.

Günün parçaları: kanama ile "regl değil" (birlikte tek değer), ağrı, duygu, uyku, "belirti yok", not, etiketler, ilaçlar, elle girilen regl işareti. `0` ve boş metin doludur, `null` boştur.

- Parça iki tarafta da varsa, günü daha yeni düzenleyen tarafın parçası bütünüyle kalır.
- Parça tek tarafta varsa o kalır.
- Gün, iki zamanın yenisini alır. Zamanlar eşitse içerik karşılaştırılır, sonuç yöne bağlı değildir.

Birbiriyle çelişen iki parçada yeni taraf geçerlidir:

| Yeni taraf | Eski taraf | Sonuç |
| --- | --- | --- |
| "Belirti yok" | Belirti etiketi | Etiket alınmaz, tetikleyiciler alınır |
| Belirti etiketi | "Belirti yok" | Seçim alınmaz, günün öbür değerleri alınır |
| Elle regl işareti, kanama yazılmamış | Kanama `Yok` ya da "regl değil" | Yalnızca o değer alınmaz, regl görünür kalır |
| Kanama `Yok` ya da "regl değil" | Elle regl işareti | İşaret saklanır ama gizli kalır, günlükteki kural gibi |

Zaman eşitse belirti etiketi "belirti yok"a üstün gelir, işaret ise gizli kalır.

Günün dışındakiler:

| Ne | Kural |
| --- | --- |
| Elle girilen aralık | Çakışanlar tek aralık olur. İşareti ve regli kalmayan aralık düşer |
| Regl | Günlerden yeniden hesaplanır. Farklı notlar alt alta yazılır, aynı not yinelenmez. `Tahmine katma` iki taraftan birinde seçiliyse kalır. Bölünen reglde not ilk parçaya gider. Regli hiç kalmayan not düşer |
| Uzun döngü yanıtı | Telefondaki geçerlidir. Döngüsü kalmayan yanıt düşer |
| Hazır etiket | Anahtarla eşlenir. Açık ya da kapalı olması telefondaki gibi kalır |
| Özel etiket | Adla eşlenir (`isSameLabelName`). Dosyadan gelen yeni etiketler sona eklenir. Türü farklı olan aynı ad numara alır: `ad 2` |
| İlaç | Ad, doz ve tür aynıysa aynı ilaçtır |
| Ayar | Telefondaki geçerlidir. Telefonda konu hiç seçilmediyse (karşılamanın ilk ekranı) dosyadaki alınır |

Bilinen sınırlar:

- **Silinen parça geri gelir.** Silme izi tutulmaz. Telefonda silinen gün, parça ya da tek bir değer (ağrı, not), kısaltılan reglin günü ya da silinen özel etiket, onu içeren eski yedekle birleştirilince geri gelir.
- **Saati ileride olan telefon kazanır.** Saati yanlışlıkla ileri alınmış telefonda yazılan eski kayıt, sonradan başka telefonda yazılan kaydın yerine geçer. Aynı telefonda yapılan her değişiklik ise saat geri alınsa da öncekinden yenidir.
- **Regl işaretinin kendi zamanı yoktur.** Yeni olup olmadığına günün zamanıyla bakılır. Öteki telefonda aynı güne sonradan yazılan ilgisiz bir etiket, işaretli günde yapılmış `Yok` düzeltmesini düşürebilir.
- **Geri alınan değişiklik eski zamanını alır.** Gün ilk haline dönünce zamanı da döner (aşağıda).
- Ücretsiz plandaki özel etiket sınırı geri yüklemeyi engellemez.

### Düzenleme zamanı

Tablo `day_edits`: gün ve UTC saniye. Kod: `lib/data/day_edits.dart`.

**Zaman yalnızca günün içeriği gerçekten değişince ilerler.** Bir regli uzatmak bütün işaretleri silip yeniden yazar, ama yalnızca eklenen günün zamanı değişir.

- Geçici tetikleyiciler bir işlemin dokunduğu günleri ve ilk hallerini bellekteki bir tabloya yazar. İşlemin sonunda (`RegulaDatabase.transaction`) içerik karşılaştırılır. Dosyada bir iz kalmaz. Yazan yöntemin bir şey yapması gerekmez, yalnızca işlem içinde çalışmalıdır. Boş not ile hiç yazılmamış not ayrı içeriktir. İşlem dışında güne yazmayı `DayWriteGuard` reddeder, hiçbir şey yazılmaz. Yoksa uygulama hemen kapanınca değişiklik zamansız kalırdı.
- Gün, son yedekten ya da açılıştan beri olan ilk haline dönerse (örneğin `Geri al`) eski zamanını da alır. Arada yedek alındıysa almaz, çünkü ara hal başka bir yerde olabilir.
- Etiket listesindeki işlemler gün düzenlemesi değildir: özel etiketi silmek, adlandırmak, kapatmak, sıralamak ve yeni sürümün bir tetikleyiciyi belirtiye çevirmesi zamanı değiştirmez.
- Hiç kaydı kalmayan günün satırı silinir.
- Reglin notu, `Tahmine katma` ve uzun döngü yanıtı günün parçası değildir, zaman taşımaz.

Şema sürümü 1 kalır, uygulama yayınlanmadı. Eski geliştirme kurulumlarında tablo yoktur, uygulama silinip yeniden kurulmalıdır.

## CSV

UTF-8, BOM ile başlar. RFC 4180: çift tırnak, satır sonu CRLF. Ayırıcı `;` (**karar**). `CsvSeparator` virgülü de bilir, ekran onu sunmaz. Şifresizdir, ekran bunu önceden söylemelidir. Yalnızca açık günlüğü içerir.

Kaydı olan her gün bir satırdır, eskiden yeniye. Boş hücre "kayıt yok", `0` sıfırdır. Başlıkları ve düzey adlarını çağıran verir (`CsvTexts`), servis metin içermez.

| Sütun | Değer |
| --- | --- |
| Gün | `YYYY-AA-GG` |
| Regl | Gün bir reglin içindeyse `1` |
| Kanama | Düzeyin adı |
| Regl değil, belirti yok | Seçildiyse `1` |
| Ağrı, duygu, uyku | Sayı, uyku dakikadır |
| Not | Metin |
| Regl notu, tahmine katma | Yalnızca reglin ilk gününde |
| Her etiket için bir sütun | Şiddet 1 ile 3, şiddeti olmayan etikette `1`. Yalnızca kaydı olan etiketler, ekran sırasıyla |
| Etiketin süresi | Etiketin hemen sağında, yalnızca süresi yazılmış etiketlerde, dakika |
| Her ilaç için bir sütun | Alındığı saatler: `08:05; 21:30`. Saati yazılmamışsa çağıranın verdiği metin |

- `=`, `+`, `-`, `@`, bunların tam genişlikli biçimleri (`＝＋－＠`), sekme ya da satır sonu ile başlayan hücrenin başına `'` konur. Baştaki boşluklar sayılmaz. Yoksa tablo programı onu formül olarak çalıştırabilir.
- `,` ya da `;` içeren hücre, ayırıcı hangisi olursa olsun tırnaklanır.
- Uzun döngü yanıtları, konular ve kapalı etiketler CSV'de yoktur. CSV geri yüklenemez.
- Bilinen sınır: liste ayırıcısı `,` olan Excel (İngilizce) dosyayı çift tıklayınca tek sütunda açabilir. `Veri > Metinden` ile doğru açılır.

## Kararlar

İnsan onayladı:

- Şifre AES-256-GCM yerine XChaCha20-Poly1305.
- Birleştirme parça parçadır. Çelişen parçalardaki iki kural yukarıdadır.
- Silinen gün ya da parça eski yedekle geri gelir. Zamanı olmayan her şeyde telefon geçerlidir.
- İmzası bozuk dosya "bu uygulamanın dosyası değil", boy alanı büyüyen dosya "kesik" görünür.
- Dosya sınırı 32 MiB.
- CSV ayırıcısı `;`.
- `hasEntries()` hayır derse ekran sormadan "yerine koy" kullanır.

## Dosya adı

`regula-2026-12-06.regula` ve `regula-2026-12-06.csv`. Ad yalnızca oluşturma gününü taşır.

## Testler

`test/services/backup/vector_v1.regula` bir kez üretildi, parolası `doğru parola`. İçinde uydurma kayıt vardır. `vector_v1_standard.regula` aynı parolayla, uygulamanın kendi ayarıyla (3 tur, 64 MiB) üretildi. Sonraki her sürüm ikisini de açmalıdır, dosyalar yeniden üretilmez. Gerçek iOS ve Android cihazı arasında deneme yapılmadı.
