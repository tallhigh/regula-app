# Bugün ekranı

Kod: `lib/features/today`. Tasarım: `Main`, `First-Use`, `Predictions-Off` ve karanlık halleri.

| Dosya | İçerik |
| --- | --- |
| `today_screen.dart` | Okuma, yazma, gün değişimi, gezinme |
| `today_data.dart` | Günlükten okunan her şey ve cetvelin verisi |
| `today_view.dart` | Görünüm. Bir şey saklamaz ve yazmaz. |
| `today_texts.dart` | Aralık cümleleri ve tarih metni |
| `today_changes.dart` | Ara kanama kaydı |
| `today_questions.dart` | Kanamanın ne olduğunu soran pencere |

## Haller

| Hal | Başlık | Altındaki satır |
| --- | --- | --- |
| Başlamış regl yok | `Cetvelin ilk kaydınla başlar` | Son reglin başlangıcını ekleme düğmesi |
| 3'ten az döngü | `Tahmin aralığı için 3 tamamlanmış döngü gerekir` | Hesaba katılan döngü sayısı |
| Aralık ileride | `28 Aralık ile 4 Ocak arasında başlayabilir` | Aralığın nedeni |
| Regl sürüyor | `Sonraki regl ... ile ... arasında başlayabilir` | Aralığın nedeni. Büyük sayının yanında `Reglin 2. günü` |
| Aralık sürüyor | `Beklenen aralık sürüyor` | Aralığın iki ucu ve nedeni |
| Aralık biteli 1 ile 7 gün | `Beklenen aralık 3 gün önce bitti` | `Yeni bir regl kaydettiğinde aralık yeniden hesaplanır.` |
| Aralık biteli 7 günden çok | `Beklenen aralık bitti` | Aynı satır, sayı yok |
| Tahminler kapalı | `Tahminler kapalı. Yalnızca kaydettiklerini görürsün.` | `Aç` tahminleri hemen açar |
| Yükleniyor | Tarih ve kilit | Okuma yarım saniyeyi geçerse `Günlük açılıyor` |
| Okunamadı | `Günlük okunamadı.` | `Yeniden dene` |

Regl, bugün reglin ilk ve son günü arasındaysa sürüyordur.

Neden cümlesi `Son 6 döngün` der. Son döngülerden biri hesaba katılmıyorsa bu doğru olmaz, `Hesaba katılan 5 döngün` yazılır. Hepsi aynı uzunluktaysa her birinin o kadar sürdüğü yazılır ve sürenin değişebileceği söylenir.

Bugünden sonraki bir gün yalnızca aralığın iki ucundan biri olarak yazılır. `texts_test.dart` bunu 500 rastgele günlükte sınar.

90 günü aşan döngü sorusu bu ekranda sorulmaz, tasarımda yeri yoktur. Yanıtsız döngü hesaba katılmaz.

## Kanama

Dokunmak hemen kaydeder. Seçili düzeye yeniden dokunmak kaydı kaldırır (`null`). Aynı düzeye 300 ms içinde ya da yazma sürerken yeniden dokunmak sayılmaz, çift dokunuş kaydı silmez. Başka bir düzeye dokunmak her zaman sayılır: yazmalar sırayla yapılır, son dokunuş kalır. Yeni bir dokunuş varsa eskisi için soru sorulmaz. `Yok` bilerek seçilmiş bir kayıttır, kendiliğinden seçili gelmez. Yazmadan önce günün kaydı yeniden okunur, ağrı ve not gibi alanlar korunur.

`Hafif`, `Orta` ya da `Yoğun` seçilince gün var olan bir regle bağlanmıyorsa sorulur: yeni regl mi, ara kanama mı. Bağlanma ölçüsü `periodReach` ile aynıdır, arada en çok bir boş gün olabilir. `Leke` sormaz ve regl başlatmaz. Vazgeçilirse bir şey yazılmaz.

Ara kanama seçilen düzeyiyle ve `notPeriod` işaretiyle yazılır (`saveBleedingInBetween`). İşaretli günde başka bir düzeye dokunulursa yeniden sorulmaz, işaret kalır. `Yok` seçilince ya da kayıt kaldırılınca işaret de düşer, sonraki kanamada yeniden sorulur.

`saveDayLog` günün bütün kaydını değiştirir. Her yazma saklanan kayıttan `copyWith` ile başlar. Hızlı etiketler gün kaydına dokunmaz, yalnızca belirti yazılınca veritabanı o günün "belirti yok" seçimini kaldırır (`docs/labels.md`).

Bir reglin notu, işareti ya da bir uzun döngü yanıtı kaybolacaksa veya iki regl birleşecekse veritabanı `ConfirmationNeeded` döndürür, ekran ikinci bir soru sorar (`period_question.dart`, bütün ekranlarda aynı). `clearedDays` ve `unflaggedDays` bu ekranda hep boştur, çünkü yalnızca regl girilirken ya da taşınırken dolar.

## Hızlı etiketler

Her dokunuş görünümü hemen değiştirir, yazmalar sırayla yapılır. Ekran görünürken etiketlerin yeri değişmez, yoksa parmağın altında kayarlardı. Sıra, ekran yeniden açılınca ya da gün değişince yenilenir. Şiddet değişince yazılmış süre korunur.

## Yenileme

- Ekran görünürken günü dakikada bir saatle karşılaştırır. Bu yüzden gece yarısından en çok bir dakika sonra yenilenir. Tek bir gece yarısı sayacı yaz saatinde ve saat değiştirilince yanlış çalışırdı.
- Uygulama öne gelince gün hemen karşılaştırılır. Arka planda sayaç durur.
- Doğru güne yazmak bu sayaca bağlı değildir. Her kayıttan hemen önce saate bakılır. Ekrandaki gün bittiyse hiçbir şey yazılmaz, ekran yeni güne geçer ve kullanıcı yeniden dokunur.
- Soru penceresi açıkken gün değişirse pencere kapanır, bir şey yazılmaz.
- `Kaydedilemedi` yazısı yeni güne ve ekrana yeniden gelince taşınmaz.

## Bilinen davranışlar

- Kaydı kaldırmak o günün hatırlatmasını geri getirmez.
- Cihazın saati geri alındıysa ilerideki bir regl bugüne çekilebilir. Bu, veri katmanının kuralıdır.

## Cetvel

- Aralık yoksa cetvel en az 42 gündür. Bu yalnızca çizim ölçüsüdür, döngü uzunluğu varsayımı değildir.
- Aralık bittiyse ekran okuyucu cümlesinde beklenen aralık geçmez. Taralı alan çizimde kalır.
- 182 günden uzun cetvel çizilmez, çizgiler birbirine girerdi. Büyük sayı ve metin kalır.
- Elle girilen regl gününün düzeyi yoktur. En alçak çubukla gösterilir, ekran okuyucu onu kanama günü sayar.
- Ara kanama kendi düzeyinde kanama çubuğu olarak çizilir, ekran okuyucu onu kanama günü sayar. Döngü gününü ve `regl sürüyor` halini etkilemez, ikisi yalnızca regllerden hesaplanır.
- Belirti noktası yoktur, çünkü `Main` tasarımında belirti kayıtlıyken de çizilmemiştir.

## Kilit düğmesi

PIN varsa kilitler. PIN yoksa kilit yoktur, düğme uygulama kilidi ekranını açar.
